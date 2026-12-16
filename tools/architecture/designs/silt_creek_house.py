"""A farmhand's two-room house on the old creek road, with an added wash room."""
from math import cos, sin, tau
from random import Random

from architecture.geometry import normalized


TITLE = "Дом у ручья Silt Creek"
CATEGORY = "Жильё"


def build(m):
    rng = Random(1977)
    blue = [m.mat("Creek blue coat " + str(i), c, .86, finish="wood")
            for i, c in enumerate(("#78929d", "#8ba1a8", "#849ba6", "#647d87"))]
    salt = m.mat("Chalked cream trim", "#d9cfb7", .82, finish="wood")
    bare = m.mat("Exposed honey pine", "#bf9367", .83, finish="wood")
    grey = m.mat("Greyed fence boards", "#968878", .91, finish="wood")
    frame = m.mat("Oil stained fir", "#655245", .87, finish="wood")
    dark = m.mat("Deep recesses", "#303336", .89)
    red = m.mat("Sunburnt red enamel", "#a14f39", .67, finish="wood")
    concrete = m.mat("Old footing blocks", "#9d9281", .93, finish="concrete")
    tin = m.mat("Pitted galvanizing", "#92958c", .62, .39, finish="concrete", double_sided=True)
    bright = m.mat("Reused sheet metal", "#b1b8b2", .51, .47, double_sided=True)
    smoke = m.mat("Soot stained iron", "#626361", .65, .42, double_sided=True)
    rust = m.mat("Scaly red oxide", "#985b44", .89, .14, finish="concrete", double_sided=True)
    steel = m.mat("Blackened hardware", "#413e37", .57, .47)
    pane = m.mat("Old single glazing", "#83a7af", .21, .22, alpha=.34)
    screen = m.mat("Bronze fly wire", "#4f5447", .76, .27, alpha=.49)
    light = m.mat("Warm kitchen bulb", "#ffd394", .35, emission=.54)
    linen = m.mat("Unbleached cotton", "#e7d9bb", .96, double_sided=True)
    denim = m.mat("Washed denim", "#3b5570", .94, double_sided=True)
    stripe = m.mat("Tomato red cotton", "#be6045", .96, double_sided=True)
    green = m.mat("Dusty jade leaves", "#819064", .85, double_sided=True)

    left, right, front, rear = -3.35, 1.59, -2.94, 4.52
    axis = (left+right)/2
    deck, course = .42, .18
    plate = deck+15*course
    pitch = .50
    peak = plate+pitch*(right-axis)
    wash_x, wash_z, wash_end = 3.53, .98, 4.14
    entry, laundry = -1.60, 2.48

    # Wall coordinates follow the boards. Positive depth always faces the yard.
    street, back = (1, 0, -front, 0), (-1, 0, rear, 180)
    east, west = (0, 1, right, -90), (0, -1, -left, 90)
    wash = (1, 0, -wash_z, 0)
    wash_side, wash_back = (0, 1, wash_x, -90), (-1, 0, wash_end, 180)

    def point(f, u, y, d):
        tx, tz, offset, _ = f
        return tx*u+tz*(offset+d), y, tz*u-tx*(offset+d)

    def trim(mat, f, u, y, d, w, h, depth):
        m.box(mat, point(f, u, y, d), (w, h, depth), f[3])

    def panel(mat, f, a, b, y0, y1, d0, d1):
        m.quad(mat, point(f, a, y0, d0), point(f, a, y1, d1),
               point(f, b, y1, d1), point(f, b, y0, d0))

    # Each board has a projecting lower edge. Boards stop at the casings,
    # with staggered butt joints and patches of the previous paint showing.
    def plank(f, a, b, y, mat):
        toe = rng.uniform(.040, .052)
        panel(mat, f, a, b, y, y+course, toe, .012)
        panel(frame, f, a, b, y, y, 0, toe)
        if rng.random() < .48 and b-a > .32:
            w = min((b-a)*.64, rng.uniform(.16, .69))
            u = rng.uniform(a, b-w)
            for t, span, h in ((.0, .54, .024), (.48, .52, .012)):
                p = u+t*w
                q = p+span*w
                m.tri(grey if mat == bare else bare, point(f, p, y, toe+.002),
                      point(f, p+(q-p)*.33, y+h, toe+.002-(toe-.012)*h/course),
                      point(f, q, y, toe+.002))

    def wall(f, a, b, openings, floor=deck, rows=15):
        top = floor+rows*course
        trim(frame, f, (a+b)/2, floor-.05, 0, b-a+.05, .122, .089)
        for i in range(rows):
            low = floor+i*course
            cuts = [(l, r) for l, r, sill, head in openings if sill <= i < head]
            start = a
            for end, resume in sorted(cuts)+[(b, b)]:
                # The dark tar paper remains visible in the joints.
                panel(dark, f, start, end, low, low+course, 0, 0)
                u = start
                while u < end:
                    v = u+rng.uniform(1.46, 2.73) if end-u > 3.15 else end
                    mat = rng.choice(blue[:3]) if rows == 15 else rng.choice((grey, blue[1], blue[3]))
                    if rng.random() < (.16 if i < 3 else .054):
                        mat = rng.choice((bare, grey, blue[3]))
                    plank(f, u+.004, v-.004, low, mat)
                    u = v
                start = resume
        if f in (street, back, wash, wash_back):
            for u in (a, b):
                trim(grey, f, u, (floor+top)/2, .006, .126, top-floor+.07, .126)

    # Timber sill on a short crawl space. Two vents have lost their covers.
    m.box(concrete, (axis, .19, (front+rear)/2), (right-left-.08, .38, rear-front-.08))
    for f, vents in ((west, (-3.46, 1.38)), (east, (-.92,)), (back, (.39, 2.36))):
        for u in vents:
            trim(dark, f, u, .21, -.034, .48, .186, .025)
            for i in (-1, 0, 1):
                trim(steel, f, u+i*.126, .21, -.014, .016, .19, .027)
    m.box(concrete, ((right+wash_x)/2, .07, (wash_z+wash_end)/2),
          (wash_x-right+.075, .14, wash_end-wash_z+.122))

    # Window heights are integral siding courses. The inner sash, uneven
    # curtain folds and the outside face of the glass occupy separate planes.
    def window(f, a, b, sill, head, patch=False):
        floor = .14 if f == wash_side else deck
        lo, hi = floor+sill*course, floor+head*course
        u, y, w, h = (a+b)/2, (lo+hi)/2, b-a, hi-lo
        trim(dark, f, u, y, -.21, w, h, .055)
        for i in range(2):
            edge = (a, b)[i]
            trim(grey, f, edge, y, -.052, .088, h+.02, .262)
            trim(salt, f, edge, y, .085, .104, h, .052)
            trim(blue[3], f, edge+(.046 if i == 0 else -.046), y, -.031, .053, h, .097)
            drop = h*rng.uniform(.31, .76)
            for k in range(6):
                x = edge+(1 if i == 0 else -1)*k*w*.048
                q = x+(1 if i == 0 else -1)*w*.048
                d0, d1 = -.14+.023*(k % 2), -.14+.023*((k+1) % 2)
                m.quad(linen, point(f, x, hi-drop, d0), point(f, x, hi, d0),
                       point(f, q, hi, d1), point(f, q, hi-drop, d1))
        panel(pane, f, a+.028, b-.028, lo, hi, -.077, -.077)
        for v in (lo+.034, y, hi-.035):
            trim(blue[3], f, u, v, -.027, w-.075, .069, .103)
        if w > 1:
            trim(salt, f, u, y, -.008, .041, h, .081)
        trim(salt, f, u, hi+.047, .029, w+.16, .106, .178)
        trim(tin, f, u, hi+.111, .078, w+.22, .029, .21)
        trim(grey, f, u, lo-.047, .026, w+.084, .124, .148)
        trim(salt, f, u, lo+.007, .057, w+.22, .061, .284)
        if patch:
            # Only the broken lower light has been boarded over. A slanted
            # cleat holds a curled strip of veneer to the replacement ply.
            trim(bare, f, (u+b)/2, (lo+y)/2+.027, .059, w/2+.065, y-lo-.029, .051)
            m.beam(grey, point(f, u-.033, lo+.14, .099),
                   point(f, b+.03, y-.094, .099), .039, .083)
            for p in (u+.024, b-.018):
                for v in (lo+.092, y-.032):
                    trim(steel, f, p, v, .09, .022, .021, .015)

    for f, a, b, lights in (
            (street, left, right, [(-3.00, -2.34, 5, 11), (-.46, .94, 4, 12)]),
            (west, -rear, -front, [(-3.61, -2.38, 4, 12), (-.49, .43, 7, 12), (1.45, 2.47, 4, 12)]),
            (east, front, rear, [(-2.31, -.96, 4, 12), (-.38, .52, 6, 12)]),
            (back, -right, -left, [(-1.04, .37, 5, 12), (1.89, 2.85, 6, 12)]),
            (wash_side, wash_z, wash_end, [(1.74, 3.19, 7, 11)])):
        doors = [(entry-.518, entry+.518, 0, 12)] if f == street else []
        if f == east:
            doors = [(wash_z, wash_end, 0, 13)]
        if f == wash_side:
            wall(f, a, b, lights, .14, 13)
        else:
            wall(f, a, b, lights+doors)
        for opening in lights:
            window(f, *opening, patch=f == street and opening[0] > -1)
    wall(wash, right, wash_x, [(laundry-.46, laundry+.46, 0, 12)], .14, 13)
    wall(wash_back, -wash_x, -right, [], .14, 13)

    # Gable boards stop under the rakes. Sloped vent blades with an odd
    # replacement slat show below the exposed ridge timber.
    for f, center in ((street, axis), (back, -axis)):
        y = plate
        while y < peak:
            high = min(y+course, peak)
            r, s = (peak-y)/pitch, (peak-high)/pitch
            ring = [point(f, center-r, y, .043), point(f, center-s, high, .009)]
            if s > 0:
                ring.append(point(f, center+s, high, .009))
            ring.append(point(f, center+r, y, .043))
            m._face(rng.choice(blue), ring)
            panel(frame, f, center-r, center+r, y, y, 0, .043)
            y = high
        trim(grey, f, center, plate, .045, right-left+.14, .097, .088)
        trim(dark, f, center, 3.64, .053, .82, .512, .066)
        for i in range(6):
            y = 3.411+i*.082
            panel(bare if i == 1 else grey, f, center-.389, center+.389,
                  y, y+.061, .156, .087)
        for side in (-1, 1):
            trim(salt, f, center+side*.418, 3.64, .104, .078, .56, .125)
            trim(salt, f, center, 3.64+side*.264, .11, .934, .067, .163)

    # Corrugations run down the pitch. The steel projects past the decking,
    # with a ragged front of rust advancing farther in the drainage troughs.
    def roof(f, a, b, base, run, slope, sheets):
        middle = (a+b)/2

        def at(u, d, h):
            return point(f, u, base-slope*d+h, d)

        def rail(mat, u, d0, d1, h, width, thick):
            m.beam(mat, at(u, d0, h), at(u, d1, h), width, thick)

        rail(grey, middle, .015, run-.075, -.036, b-a-.084, .065)
        trim(frame, f, middle, base-slope*(run-.102)-.101, run-.102, b-a-.086, .145, .079)
        count = round((b-a)/.59)
        for i in range(count+1):
            edge = i in (0, count)
            u = a+.075+(b-a-.15)*i/count
            rail(grey if edge else frame, u, .015, run-.135, -.131, .087, .13)
            if edge:
                rail(salt, u+(-.042 if i == 0 else .042), 0, run-.056, -.076, .051, .133)

        span = (b-a)/len(sheets)
        waves = round(span/.105)
        for j, mat in enumerate(sheets):
            start = a+span*j
            lip = run+rng.uniform(-.026, .019)
            split = mat == tin or mat == smoke
            if j:
                rail(rust if mat == rust else tin, start, 0, lip, .018, .035, .031)
            last = None
            for i in range(4*waves+1):
                theta = tau*i/4
                height = .017-.011*cos(theta)
                grad = .011*tau*waves/span*sin(theta)
                tx, tz = f[:2]
                normal = normalized((slope*tz-grad*tx, 1, -slope*tx-grad*tz))
                u = start+i*span/(4*waves)
                end = at(u, lip, height)
                runout = rng.uniform(.017, .11) * (1.55 if i % 4 == 0 else .6)
                join = at(u, lip-runout, height) if split else end
                current = (at(u, 0, height), join, end, normal)
                if last:
                    normals = (last[3], normal, normal, last[3])
                    m._face(mat, (last[0], current[0], join, last[1]), normals=normals)
                    if split:
                        m._face(rust, (last[1], join, end, last[2]), normals=normals)
                last = current

    z0, z1 = front-.29, rear+.29
    roof((0, 1, axis, -90), z0, z1, peak, 2.83, pitch,
         [tin, rust, smoke, tin, bright, tin, tin, rust, smoke, tin])
    roof((0, -1, -axis, 90), -z1, -z0, peak, 2.83, pitch,
         [tin, smoke, tin, bright, tin, rust, rust, tin, smoke, tin])
    for side in (-1, 1):
        m.beam(tin, (axis, peak+.064, (z0+z1)/2),
               (axis+side*.169, peak-.016, (z0+z1)/2), z1-z0+.056, .031)
    m.box(smoke, (axis, peak-.07, (z0+z1)/2), (.14, .22, z1-z0))

    # Repaired stove flue in the west slope, with a folded flashing,
    # two clamp bands and the rain cap standing off the blackened mouth.
    cx, cz = -1.87, 2.86
    hy = peak-pitch*(axis-cx)
    m.beam(smoke, (cx-.271, hy-.089, cz), (cx+.271, hy+.182, cz), .54, .046)
    m.cyl(smoke, (cx, hy+.091, cz), .205, .25, 16, .125)
    m.cyl(steel, (cx, (5.00+hy)/2, cz), .108, 5.00-hy, 16)
    for y in (hy+.291, 4.85):
        m.cyl(rust, (cx, y, cz), .121, .054, 16)
    for sign in (-1, 1):
        m.box(steel, (cx+sign*.087, 5.042, cz), (.025, .134, .042))
    m.cyl(smoke, (cx, 5.152, cz), .197, .112, 16, .033)

    # The wash room fits below the tails of the original rafters.
    roof(east, wash_z-.187, wash_end+.204, 2.735, 2.229, .119,
         [smoke, tin, rust, tin])
    for f, start, end in ((wash, right, wash_x), (wash_back, -wash_x, -right)):
        ha, hb = (2.735-.119*(abs(u)-right) for u in (start, end))
        m.quad(grey, point(f, start, 2.472, .011), point(f, start, ha, .011),
               point(f, end, hb, .011), point(f, end, 2.472, .011))
        m.beam(frame, point(f, start, ha-.11, .052), point(f, end, hb-.11, .052), .069, .124)
    trim(grey, wash_side, (wash_z+wash_end)/2, 2.405, .029, wash_end-wash_z+.103, .091, .095)

    # The covered stoop has a clear opening in front of the screen door.
    # A 75 mm bevel joins each riser to the next walkable surface.
    def tread(f, u, width, start, end, top, mat):
        a, b = u-width/2, u+width/2
        h = top-.14
        panel(mat, f, a, b, top, top, end-.075, start)
        panel(mat, f, a, b, top-.075, top, end, end-.075)
        panel(frame, f, a, b, h, top-.075, end, end)
        panel(frame, f, a, b, h, h, start, end)
        panel(frame, f, a, b, top, h, start, start)
        for side in (a, b):
            edge = [point(f, side, h, start), point(f, side, top, start),
                    point(f, side, top, end-.075), point(f, side, top-.075, end),
                    point(f, side, h, end)]
            m._face(mat, edge if side == a else edge[::-1])

    x0, x1, landing = -3.135, 1.254, 1.40
    mid = (x0+x1)/2
    trim(frame, street, mid, .284, .63, x1-x0, .199, 1.26)
    for i in range(8):
        d0, d1 = i*.1575, (i+1)*.1575
        panel(grey if i in (1, 2, 6) else bare, street, x0, x1, deck, deck, d1-.008, d0)
        panel(frame, street, x0, x1, deck, deck, d1, d1-.008)
    for x in (x0, x1):
        m.box(grey, (x, .38, front-.63), (.021, .079, 1.26))
    tread(street, mid, x1-x0, 1.26, landing, deck, grey)
    for i in range(2):
        d = landing+i*.32
        tread(street, entry, 1.40, d, d+.32, .28-.14*i, bare)
    for x in (entry-.576, entry+.576):
        m.beam(frame, (x, .261, front-1.305), (x, .053, front-1.836), .099, .107)
    tread(wash, laundry, 1.22, .051, .844, .14, concrete)

    roof(street, x0-.133, x1+.133, 3.042, 1.612, .19,
         [rust, tin, smoke, tin, tin, bright])
    trim(frame, street, mid, 2.531, 1.253, x1-x0+.131, .145, .139)
    trim(grey, street, mid, 2.887, .058, x1-x0+.044, .136, .121)
    posts = (x0+.118, -.723, x1-.118)
    for i, x in enumerate(posts):
        for d in (.199, 1.253):
            m.box(concrete, point(street, x, .096, d), (.27, .192, .268))
        trim(frame, street, x, 1.438, 1.253, .13, 2.056, .127)
        trim(grey if i == 1 else bare, street, x, 1.499, 1.321, .116, 1.96, .031)
        trim(smoke, street, x, .50, 1.253, .151, .164, .179)
        for y in (.491, 2.369):
            trim(steel, street, x, y, 1.345, .037, .037, .021)
        if i != 1:
            dx = .374 if i == 0 else -.374
            p = point(street, x, 2.101, 1.253)
            m.beam(frame, p, point(street, x+dx, 2.495, 1.253), .076, .089)
            m.beam(grey, p, point(street, x, 2.712, .657), .082, .098)
            for h in (.725, 1.19):
                trim(grey, street, x, h, .64, .069, .093, 1.277)
    for h in (.722, 1.185):
        trim(bare if h > 1 else grey, street, sum(posts[1:])/2, h, 1.268,
             posts[2]-posts[1], .105, .078)
    for i in range(5):
        trim(grey, street, -.516+i*.353, .95, 1.265, .056, .427, .066)

    # A red screen door over a recessed, darker inner door. The fine bronze
    # mesh is held by narrow stops and guarded by three bars below the latch.
    for f, u, half, floor in ((street, entry, .518, deck), (wash, laundry, .46, .14)):
        middle = floor+1.08
        trim(dark, f, u, middle, -.182, half*2, 2.16, .07)
        trim(tin, f, u, floor+.015, .034, half*2, .03, .207)
        trim(salt, f, u, floor+2.202, .036, 2*half+.124, .102, .164)
        for side in (-1, 1):
            trim(salt, f, u+side*half, middle, .013, .086, 2.17, .216)
            for h in (.245, 1.896):
                trim(steel, f, u-half+.049, floor+h, .09, .088, .139, .029)
        trim(steel, f, u+half-.093, floor+1.024, .093, .074, .161, .031)
        trim(tin, f, u+half-.099, floor+1.025, .139, .057, .057, .106)
        trim(steel, f, u+half-.133, floor+1.025, .182, .126, .039, .035)
    trim(blue[3], street, entry, 1.524, -.129, .929, 2.047, .065)
    for i in (-1, 1):
        trim(dark, street, entry+i*.187, 1.998, -.087, .333, .799, .033)
        trim(frame, street, entry+i*.19, .998, -.084, .337, .677, .049)
        trim(red, street, entry+i*.432, 1.5, .047, .085, 2.097, .071)
    for y, h in ((.531, .157), (1.451, .093), (2.483, .132)):
        trim(red, street, entry, y, .047, .79, h, .071)
    panel(screen, street, entry-.429, entry+.429, .56, 2.48, .035, .035)
    for y in (.844, 1.024, 1.204):
        trim(grey, street, entry, y, .054, .788, .025, .033)
    for i in range(1, 26):
        p = entry-.398+i*.031
        panel(steel, street, p, p+.0024, .58, 2.438, .043, .043)
    for i in range(1, 59):
        y = .597+i*.031
        panel(steel, street, entry-.392, entry+.392, y, y+.0024, .044, .044)
    trim(grey, street, entry, .739, .039, .064, .304, .061)
    for side in (-1, 1):
        m.beam(red, (entry+side*.397, 2.193, front-.053),
               (entry+side*.184, 2.434, front-.053), .044, .049)

    # Bolt-on mailbox and a bent metal shade under the porch rafters.
    trim(red, street, -.783, 1.473, .101, .341, .284, .155)
    trim(smoke, street, -.783, 1.599, .123, .37, .055, .189)
    trim(linen, street, -.783, 1.493, .184, .185, .052, .017)
    trim(frame, street, -.783, 1.917, .062, .36, .194, .066)
    m.sign("17", point(street, -.783, 1.917, .099), .229, .147, color="#edd8ae")
    trim(steel, street, -.783, 2.404, .094, .117, .163, .141)
    m.beam(steel, (-.783, 2.439, front-.121), (-.783, 2.476, front-.313), .039)
    m.cyl(smoke, (-.783, 2.404, front-.31), .154, .142, 16, .046)
    m.cyl(light, (-.783, 2.31, front-.31), .054, .107, 12, .071)

    # The wash room door is cobbled together from fence pickets.
    for i in range(7):
        trim(bare if i in (0, 3) else grey, wash, laundry+(i-3)*.116,
             1.223, -.031, .109, 2.117, .069)
    for y in (.447, 2.013):
        trim(blue[3], wash, laundry, y, .033, .808, .129, .058)
    m.beam(frame, point(wash, laundry-.337, .494, .025),
           point(wash, laundry+.336, 1.964, .025), .043, .097)
    trim(frame, east, (wash_z+wash_end)/2, 2.686, .053, wash_end-wash_z+.08, .177, .112)

    # A bowed line carries a work shirt, an old towel and a pair of jeans.
    # The top edges share the cable curve. The hems bell out in a breeze.
    pole_x, pole_z = 3.325, -2.707
    m.box(concrete, (pole_x, .098, pole_z), (.26, .196, .26))
    m.box(frame, (pole_x, 1.205, pole_z), (.109, 2.244, .118))
    m.box(grey, (pole_x, 2.237, pole_z), (.493, .092, .089))
    trim(bare, wash, pole_x, 2.314, .091, .102, .216, .129)

    def line(z):
        t = (z-pole_z)/(wash_z-pole_z)
        return pole_x, 2.246+.074*t-.722*t*(1-t), z

    for i in range(14):
        m.beam(steel, line(pole_z+(wash_z-pole_z)*i/14),
               line(pole_z+(wash_z-pole_z)*(i+1)/14), .013)

    def cloth(mat, z, rings, border=()):
        # A strip is defined by a center along the line, drop, width and drift.
        prev = []
        for k, (drop, width, offset) in enumerate(rings):
            row = []
            for j in range(11):
                x, y, u = line(z+offset+(j/10-.5)*width)
                wave = sin(1.71*j+drop)*.033
                p = (x+drop*.135+wave*min(1, drop*5), y-drop+wave*drop*.38, u)
                row.append(p)
                if prev and j:
                    fabric = stripe if k in border else mat
                    m.tri(fabric, prev[j-1], prev[j], row[j])
                    m.tri(fabric, prev[j-1], row[j], row[j-1])
            prev = row
        for side in (-1, 1):
            x, y, u = line(z+side*(rings[0][1]/2-.034))
            m.beam(bare, (x-.024, y-.06, u), (x+.023, y+.053, u), .026, .035)

    cloth(linen, -2.025, [(0, .454, 0), (.074, .668, 0), (.23, .849, .008),
                         (.274, .498, .015), (.711, .559, .078)])
    cloth(linen, -1.121, [(0, .63, 0), (.461, .644, .03), (.526, .644, .035),
                         (.576, .647, .039), (.602, .641, .043), (.66, .64, .051)], (2, 4))
    cloth(denim, -.244, [(0, .482, 0), (.271, .508, .026)])
    for side in (-1, 1):
        z = -.218+side*.127
        # Each leg fans away from the crotch and shares the waist's last row.
        for j in range(5):
            hem = []
            for i in (j, j+1):
                a = z+(i/5-.5)*.254
                wave = sin(1.71*(i+(5 if side > 0 else 0))+.271)*.033
                x, y, _ = line(a)
                hem.append(((x+.271*.135+wave, y-.271+wave*.103, a),
                            (x+.114+wave, y-.969+wave, z+.12+side*.049+(i/5-.5)*.183)))
            m.quad(denim, hem[0][0], hem[1][0], hem[1][1], hem[0][1])

    # A short crate bench and a salvaged paint pail stay behind the rail.
    for x in (-.358, .843):
        trim(frame, street, x, .616, .399, .107, .398, .383)
    for i in range(3):
        trim(bare if i == 2 else grey, street, .244, .844, .27+i*.139, 1.392, .069, .131)
    trim(blue[3], street, .244, .653, .407, 1.21, .121, .074)
    px, pz = -2.668, front-.381
    m.cyl(red, (px, .568, pz), .127, .296, 12, .165)
    m.cyl(tin, (px, .712, pz), .172, .031, 12)
    m.cyl(frame, (px, .731, pz), .147, .013, 12)
    for i in range(17):
        angle, length = i*2.39, .256-.01*i
        h = .849+i*.016
        tip = (px+cos(angle)*length, h, pz+sin(angle)*length)
        l, r = [(px+cos(angle)*length*.58+sgn*.046*sin(angle), .674+h*.18+i*.008,
                 pz+sin(angle)*length*.58-sgn*.046*cos(angle)) for sgn in (-1, 1)]
        mid = ((l[0]+r[0])*.5, l[1]+.029, (l[2]+r[2])*.5)
        for side in (l, r):
            m.tri(green, (px, .726, pz), side, mid)
            m.tri(green, mid, side, tip)

    # The meter and conduit sit between two windows on the creek side.
    trim(grey, west, -.956, 1.563, .062, .442, .897, .078)
    trim(smoke, west, -.956, 1.559, .147, .34, .71, .156)
    trim(tin, west, -.956, 1.442, .231, .303, .387, .046)
    trim(dark, west, -.956, 1.729, .239, .213, .128, .042)
    trim(linen, west, -.956, 1.729, .265, .162, .086, .011)
    for z, low, high in ((.953, 1.87, 2.834), (.896, .157, 1.215), (1.016, .157, 1.215)):
        m.cyl(tin, (left-.14, (low+high)*.5, z), .024, high-low, 8)
    for y in (.362, 1.077, 2.557):
        trim(steel, west, -.956, y, .085, .216, .038, .179)

    # Back-of-house drying vent and short gutter discharging to a water butt.
    trim(dark, wash_back, -2.376, 1.785, .051, .598, .369, .076)
    for i in range(4):
        h = 1.615+.09*i
        panel(tin, wash_back, -2.676, -2.076, h, h+.085, .163, .09)
    trim(tin, wash_back, -2.376, 1.996, .088, .656, .047, .217)
    trim(smoke, wash_side, 2.604, 2.406, .283, 3.516, .109, .134)
    trim(tin, wash_side, 2.604, 2.462, .341, 3.516, .038, .047)
    for z in (1.127, 2.423, 3.288, 4.063):
        m.beam(steel, (wash_x, 2.203, z), (wash_x+.289, 2.399, z), .048)
    x, z = 3.107, 4.509
    m.beam(tin, (wash_x+.277, 2.403, 4.271), (x, 2.22, z), .077)
    m.cyl(tin, (x, 1.638, z), .046, 1.208, 10)
    trim(steel, wash_back, -x, 1.546, .189, .051, .048, .395)
    m.cyl(blue[3], (x, .477, z), .284, .954, 16)
    for y in (.041, .315, .642, .954):
        m.cyl(rust, (x, y, z), .297, .047, 16)
    m.cyl(dark, (x, .977, z), .269, .009, 16)
    trim(tin, wash_back, -x, .172, .68, .047, .038, .11)

    # Split boards under the kitchen sill, stacked clear of the damp ground.
    for x in (-2.238, -.905):
        m.box(concrete, (x, .089, rear+.17), (.206, .178, .271))
        m.box(frame, (x, .505, rear+.252), (.079, .823, .068))
    for i in range(8):
        for j in range(2):
            m.box(rng.choice((grey, bare, frame)),
                  (-1.59+rng.uniform(-.116, .116), .213+i*.081, rear+.095+j*.099),
                  (rng.uniform(1.61, 1.99), .073, .091))
