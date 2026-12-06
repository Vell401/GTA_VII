"""Two stepped row houses sharing a court stair on a San Francisco corner lot."""
from math import atan2, ceil, cos, degrees, hypot, pi, sin


TITLE = "Дуплекс Laurel Walk"
CATEGORY = "Жильё"


def build(m):
    ochre = m.mat("Laurel golden ochre render", "#d5a267", .88, finish="plaster")
    rose = m.mat("Laurel terra rosa render", "#b96e5e", .87, finish="plaster")
    reveal = m.mat("Limewashed reveals", "#e7d5b8", .84, finish="plaster")
    biscuit = m.mat("Buff precast bay surrounds", "#dbc5a0", .77, finish="concrete")
    paving = m.mat("Sandblast limestone", "#c5b39a", .89, finish="concrete")
    mortar = m.mat("Laurel retaining wall joints", "#81766a", .94, finish="concrete")
    stones = [m.mat("Franciscan sandstone " + str(i), c, .89, finish="concrete")
              for i, c in enumerate(("#a2917f", "#bfac94", "#b2a08c", "#b7a593"))]
    bronze = m.mat("Oxidised bronze sash", "#485451", .40, .43)
    dark = m.mat("Charcoal cleats and flashings", "#414744", .56, .38)
    green = m.mat("Laurel green enamel", "#47665e", .43, .28)
    bay_green = m.mat("Celadon zinc panels", "#85998d", .53, .34)
    glass = m.mat("Bay smoky blue glass", "#63929b", .18, .24)
    high_glass = m.mat("Silver blue hopper lights", "#96afb0", .23, .21)
    privacy = m.mat("Reeded sea glass", "#829d92", .34, .15)
    cedar = m.mat("Honey cedar slats", "#af7950", .72, finish="wood")
    walnut = m.mat("Oiled entry walnut", "#77553e", .62, finish="wood")
    brass = m.mat("Satin brass fittings", "#ba9c67", .35, .59)
    shade = m.mat("Terrace decking and earth", "#716153", .91)
    opal = m.mat("Frosted canopy lights", "#fff0ce", .30, emission=.32)
    leaves = m.mat("Sage leaves", "#678677", .81)
    pale_leaf = m.mat("Silver leaf undersides", "#92a18a", .81)

    def face(a, b):
        x, z = a
        dx, dz = b[0]-x, b[1]-z
        length = hypot(dx, dz)
        return x, z, dx/length, dz/length, length, degrees(atan2(-dz, dx))

    def point(f, u, y, out):
        x, z, tx, tz, _, _ = f
        return x+tx*u+tz*out, y, z+tz*u-tx*out

    def member(mat, f, u, y, out, w, h, d):
        m.box(mat, point(f, u, y, out), (w, h, d), f[5])

    def panel(mat, f, a, b, low, high, outer=0, depth=.22):
        if b-a > .001 and high-low > .001:
            member(mat, f, (a+b)/2, (low+high)/2, outer-depth/2, b-a, high-low, depth)

    def offset(path, distance):
        faces = [face(a, b) for a, b in zip(path, path[1:])]
        strip = []
        for i, (x, z) in enumerate(path):
            f, g = faces[max(0, i-1)], faces[min(i, len(faces)-1)]
            factor = distance/(1+f[2]*g[2]+f[3]*g[3])
            strip.append((x+(f[3]+g[3])*factor, z-(f[2]+g[2])*factor))
        return strip

    def ledge(mat, path, outer, inner, low, high):
        ring = offset(path, outer) + offset(path, inner)[::-1]
        m.prism(mat, ring, low, high)

    def retainer(f, a, b, bottom, top, seed, solid_footing=False):
        if not solid_footing:
            panel(mortar, f, a, b, bottom, top)
        rows = max(1, round((top-bottom)/.39))
        for j in range(rows):
            y0, y1 = bottom+j*(top-bottom)/rows, bottom+(j+1)*(top-bottom)/rows
            u, tile = a, 0
            while u < b-.015:
                width = .66+.14*((seed+tile*2+j)%4)
                if tile == 0 and j%2:
                    width *= .57
                end = min(b, u+width)
                if b-end < .26:
                    end = b
                i = (tile*3+j+seed)%4
                panel(stones[i], f, u+.009, end-.009, y0+.009, y1-.009, .032+.007*i, .066)
                u, tile = end, tile+1

    # A continuous stone footing follows both parcels. The back of the high
    # retaining wall contains a door into the bicycle store below house 420.
    wl, wr, wf, wb = -6.19, -.43, -3.4, 4.0
    el, er, ef, eb = -.32, 5.89, -2.13, 5.28
    joint = -.375
    high_site = [(joint,ef-.10),(4.91,ef-.10),(er+.10,ef+.98),
                 (er+.10,eb+.10),(joint,eb+.10)]
    site = [(wl-.10,wf-.10),(joint,wf-.10),*high_site,
            (joint,wb+.10),(wl-.10,wb+.10)]
    # Adjacent edges at the seam change height above the common first course.
    m.prism(mortar, site, 0, .34)
    for i, (a, b) in enumerate(zip(site, site[1:]+site[:1])):
        f = face(a, b)
        retainer(f, 0, f[4], .01, .34, i, solid_footing=True)
    m.prism(mortar, high_site, 2.68, 2.80)
    m.prism(paving, high_site, 2.80, 2.86)
    for i, (a, b) in enumerate(zip(high_site, high_site[1:]+high_site[:1])):
        f = face(a, b)
        if i != 2:
            retainer(f, 0, f[4], .34, 2.68, i+3)
            continue
        pos = f[4]-.94
        lo, hi = pos-.54, pos+.54
        retainer(f, 0, lo, .34, 2.68, 3)
        retainer(f, hi, f[4], .34, 2.68, 6)
        retainer(f, lo, hi, 2.18, 2.68, 4)
        panel(dark, f, lo, hi, .34, 2.18, -.12, .09)
        panel(green, f, lo+.046, hi-.046, .35, 2.13, -.085, .06)
        for j in range(7):
            member(bronze, f, pos, 1.62+j*.058, -.042, .74, .027, .045)
        member(brass, f, pos-.35, 1.21, -.012, .12, .032, .086)
        member(paving, f, pos, .094, .39, 1.23, .188, .48)
        member(paving, f, pos, .26, .13, 1.23, .16, .40)

    def window(f, a, b, sill, head, kind):
        w, h, u = b-a, head-sill, (a+b)/2
        member(bronze, f, u, sill+h/2, -.115, w, h, .09)
        divs = 2 if w > 1.72 else 1
        member(privacy if kind == "bath" else glass, f, u, sill+h/2, -.061,
               w-.095, h-.10, .032)
        transom = head-(.40 if h < 1.6 else .49)
        if kind != "bath":
            panel(high_glass, f, a+.051, b-.051, transom+.020, head-.050, -.034, .014)
            member(bronze, f, u, transom, -.026, w-.070, .045, .050)
        for j in range(1, divs):
            member(bronze, f, a+w*j/divs, (sill+head)/2, -.015, .062, h-.070, .078)
        member(biscuit, f, u, sill-.043, .020, w+.106, .090, .345)
        if kind == "juliet":
            member(dark, f, u, sill-.103, .154, w+.22, .105, .52)
            for hrail in (.21, .46, .71, .98):
                member(bronze, f, u, sill+hrail, .381, w+.18, .040, .045)
            for j in range(3):
                member(green, f, a-.05+j*(w+.10)/2, sill+.486, .382, .045, 1.02, .055)
            for end in (a-.05, b+.05):
                member(bronze, f, end, sill+.98, .164, .045, .045, .46)
        if kind == "shade":
            for j in range(4):
                member(cedar, f, u, head+.11, .13+j*.105, w+.25, .085, .068)
            for end in (a+.105, b-.105):
                member(bronze, f, end, head+.062, .212, .040, .08, .51)

    def portal(f, a, b, floor, head, number):
        u, h = (a+b)/2, head-floor
        panel(walnut, f, a, b, floor, head, -.126, .12)
        # A sidelight, a fluted door leaf, a deep pull and an actual mail lid.
        panel(green if number == "418" else walnut, f, a+.057, a+1.012,
              floor+.024, head-.066, -.052, .08)
        for j in range(6):
            member(cedar, f, a+.135+j*.147, floor+1.29, -.042, .014, 1.76, .045)
        panel(privacy, f, a+1.055, b-.046, floor+.27, head-.078, -.048, .052)
        for j in range(3):
            member(bronze, f, a+1.09+j*(b-a-1.16)/2, floor+1.29, -.011,
                   .021, h-.38, .052)
        for v in (.87, 1.27):
            member(brass, f, a+.85, floor+v, .006, .038, .046, .13)
        member(brass, f, a+.85, floor+1.07, .065, .039, .44, .043)
        member(dark, f, a+.39, floor+.722, -.005, .373, .080, .068)
        member(brass, f, a+.39, floor+.745, .037, .373, .035, .063)
        member(brass, f, u, floor+.022, -.012, b-a+.026, .044, .295)
        side = b+(f[4]-b)/2
        member(bronze, f, side, floor+1.47, .028, .245, .45, .070)
        m.sign(number, point(f, side, floor+1.55, .066), .207, .093,
               yaw=f[5], color="#f4dcaf")
        member(brass, f, side, floor+1.33, .072, .057, .058, .030)
        member(dark, f, side, floor+2.01, .068, .14, .28, .17)
        member(opal, f, side, floor+2.016, .156, .105, .17, .02)

    def wall(f, mat, floor, height, openings):
        last = 0
        for center, width, sill, head, kind in openings:
            a, b = center-width/2, center+width/2
            panel(mat, f, last, a, floor, floor+height)
            panel(mat, f, a, b, floor, floor+sill)
            panel(mat, f, a, b, floor+head, floor+height)
            if kind in ("418", "420"):
                portal(f, a, b, floor+sill, floor+head, kind)
            else:
                window(f, a, b, floor+sill, floor+head, kind)
            last = b
        panel(mat, f, last, f[4], floor, floor+height)

    def canted_light(f, floor, height, casing):
        w, sill, head = f[4], floor+.40, floor+height-.19
        panel(casing, f, 0, w, floor, sill)
        panel(casing, f, 0, w, head, floor+height)
        for a,b in ((0,.074),(w-.074,w)):
            panel(bronze, f, a, b, sill, head, .037, .20)
        member(glass, f, w/2, (sill+head)/2, -.088, w-.104, head-sill, .044)
        panel(high_glass, f, .056, w-.056, head-.42, head-.045, -.053, .012)
        for y in (sill+.035, head-.434, head-.034):
            member(bronze, f, w/2, y, -.035, w-.09, .052, .078)
        if w > 1.60:
            member(bronze, f, w*.53, (sill+head)/2, -.017, .067, head-sill, .096)

    lower_w = [(wl,wf),(-2.51,wf),(-2.51,wf+.83),(wr,wf+.83),(wr,wb),(wl,wb)]
    lower_e = [(el,ef+.80),(1.83,ef+.80),(1.83,ef),(4.84,ef),
               (er,ef+1.05),(er,eb),(el,eb)]
    upper_w = [(wl,wf),(-5.83,wf),(-5.83,wf-.94),(-5.36,wf-1.42),
               (-3.52,wf-1.42),(-2.31,wf-.57),(-2.31,wf),(wr,wf),(wr,wb),(wl,wb)]
    upper_e = [(el,ef),(2.00,ef),(2.00,ef-.66),(4.91,ef-.66),
               (6.51,ef+.94),(6.51,ef+3.01),(er,ef+3.01),(er,eb),(el,eb)]
    storey = 2.92
    for east, lower, upper, base, render, casing in (
            (False,lower_w,upper_w,.36,ochre,biscuit),(True,lower_e,upper_e,2.86,rose,bay_green)):
        m.prism(paving, lower, base-.027, base+.035)
        for level in range(3):
            plan = lower if level == 0 else upper
            floor = base+level*storey
            if level:
                m.prism(render, plan, floor-.105, floor)
            for i,(a,b) in enumerate(zip(plan, plan[1:]+plan[:1])):
                f = face(a,b)
                span = f[4]
                height = storey-.105
                if level and i in (2,3,4):
                    canted_light(f, floor, height, casing)
                    continue
                if level and i in (1,5):
                    panel(casing, f, 0, span, floor, floor+height)
                    for j in range(max(1, round(span/.17))):
                        member(cedar, f, .085+j*.16, floor+height/2, .041,
                               .060, height-.15, .110)
                    continue
                openings = []
                entry = not level and i == (0 if east else 2)
                entry_upper = level and i == (0 if east else 6)
                rear = i == ((7 if east else 8) if level else (5 if east else 4))
                side = i == ((6 if east else 9) if level else (4 if east else 5))
                if entry:
                    openings = [(span/2-.080, 1.44, 0, 2.27, "420" if east else "418")]
                elif entry_upper:
                    openings = [(span/2, min(1.43,span-.39), .19 if level==1 else .83,
                                 2.40, "juliet" if level==1 else "shade")]
                elif rear:
                    openings = [(span*.27, 1.74, .82, 2.27, "plain"),
                                (span*.76, 1.05, 1.11, 2.28, "bath")]
                elif side and span > 5.0:
                    openings = [(span*.26, 1.62, .83, 2.32, "plain"),
                                (span*.75, 1.63 if level else 1.29, .99, 2.31, "plain")]
                elif side:
                    openings = [(span*.58, 1.66, .90, 2.33, "shade" if level==2 else "plain")]
                elif not level and i == (2 if east else 0):
                    openings = [(span/2, span-.61, .65, 2.39, "plain")]
                elif not level and east and i == 3:
                    openings = [(span/2, span-.28, .65, 2.39, "plain")]
                wall(f, reveal if entry else render, floor, height, openings)
            if level:
                path = upper[1:7]
                ledge(dark, path, .204, -.055, floor-.132, floor-.096)
                ledge(casing, path, .233, -.080, floor-.095, floor+.135)
                ledge(casing, path, .094, -.075, floor+.324, floor+.407)
        roof = base+3*storey
        m.prism(paving, upper, roof-.107, roof+.064)
        ledge(casing, upper[1:7], .263, -.093, roof-.248, roof+.073)
        ledge(dark, upper[1:7], .281, -.095, roof+.073, roof+.106)
        # Terrace parapets stand back from the projecting corner glass.
        x0,x1,z0,z1 = (el,er,ef,eb) if east else (wl,wr,wf,wb)
        inset = .14
        rect = [(x0+inset,z0+inset),(x1-inset,z0+inset),
                (x1-inset,z1-inset),(x0+inset,z1-inset)]
        for i,(a,b) in enumerate(zip(rect, rect[1:]+rect[:1])):
            f = face(a,b)
            member(render, f, f[4]/2, roof+.354, 0, f[4]+.092, .582, .20)
            member(casing, f, f[4]/2, roof+.674, 0, f[4]+.115, .063, .24)
            member(bronze, f, f[4]/2, roof+1.07, -.043, f[4]+.075, .051, .059)
            count = ceil(f[4]/1.25)
            for j in range(count):
                member(bronze, f, (j+.5)*f[4]/count, roof+.879, -.043, .04, .37, .045)

    # Each flight has separate stone treads on inclined steel stringers. The
    # higher threshold and the ground approach use separate lanes at the west end.
    x0, run, y0, rise = 1.38, .295, .14, .17
    x1, mid, top = x0+8*run, y0+8*rise, y0+16*rise
    front, back = -4.70, -3.38
    landing = [(x1,-5.30),(4.98,-5.30),(5.10,-5.18),(5.10,-2.77),(x1,-2.77)]
    m.prism(dark, landing, mid-.215, mid-.11)
    m.prism(paving, landing, mid-.11, mid)
    for z in (-5.08,-2.96):
        m.box(stones[0], (4.83,.13,z), (.36,.26,.38))
        m.box(green, (4.83,(mid-.20+.26)/2,z), (.118,mid-.46,.118))
    for x,z in ((x0+.025,front),(x1-.06,back)):
        m.box(dark,(x,y0-.045 if z==front else mid-.083,z),( .18,.09,1.13))
    apron = [(-.02,-5.34),(x0,-5.34),(x0,-4.06),(-.14,-4.06),(-.14,-5.22)]
    m.prism(paving, apron, 0, y0)
    upper_landing = [(-.19,-4.035),(x0,-4.035),(x0,ef+.83),(-.19,ef+.83)]
    m.prism(dark, upper_landing, top-.205, top-.111)
    m.prism(paving, upper_landing, top-.111, top)
    m.box(green, (.04,1.38,-3.86), (.10,2.72,.10))

    def guard(a, b, h=.95, close_ends=True):
        length = hypot(b[0]-a[0], b[2]-a[2])
        for lift, width in ((.33,.026),(.63,.026),(h,.053)):
            m.beam(bronze, (a[0],a[1]+lift,a[2]), (b[0],b[1]+lift,b[2]), width)
        count = max(1, ceil(length/.88))
        for j in range(count+int(close_ends)):
            t = j/count
            x,y,z = (v+(w-v)*t for v,w in zip(a,b))
            m.box(green, (x,y+h/2-.036,z), (.044,h+.072,.050))

    for start, direction, low, z in ((x0,1,y0,front),(x1,-1,mid,back)):
        for off in (-.43,.43):
            m.beam(green,(start+.014*direction,low+.008,z+off),
                   (start+(8*run-.012)*direction,low+8*rise-.092,z+off),.086,.16)
        for j in range(8):
            x = start+direction*run*(j+.5)
            y = low+rise*(j+1)
            m.box(paving,(x,y-.048,z),(run+.014,.096,1.22))
            m.box(biscuit,(x-direction*(run/2-.011),y-.062,z),(.032,.068,1.231))
        for off in (-.56,.56):
            guard((start+direction*run/2,low+rise,z+off),
                  (start+direction*run*7.5,low+8*rise,z+off))
    for a,b in zip(landing,landing[1:]):
        guard((a[0],mid,a[1]),(b[0],mid,b[1]),close_ends=False)
    guard((-.14,top,-3.98),(x0-.02,top,-3.98))
    guard((-.14,top,-1.47),(-.14,top,-3.98),close_ends=False)
    panel_face = face(landing[0], landing[1])
    member(green,panel_face,.62,mid-.13,.015,1.02,.16,.045)
    m.sign("LAUREL WALK",point(panel_face,.62,mid-.127,.042),.88,.085,color="#f1dbb5")
    for j in range(2):
        m.box(paving,(-1.48,.09+j*.09,-4.39+j*.295),(1.98,.18+j*.18,.30))
    m.box(paving,(-1.48,.19,(-3.946+wf+.86)/2),(1.98,.34,wf+.86+3.946))
    m.box(walnut,(-1.48,3.141,wf+.39),(1.97,.08,.87))
    m.box(opal,(-1.48,3.093,wf+.16),(.38,.022,.12))

    def agave(x, y, z, r):
        for i in range(11):
            ang = 2*pi*i/11
            dx,dz = cos(ang),sin(ang)
            length = r*(.72+.13*(i%3))
            start = (x,y,z)
            mid = (x+dx*length*.45,y+r*.48,z+dz*length*.45)
            tip = (x+dx*length,y+r*(.67+.12*(i%3)),z+dz*length)
            a = (mid[0]-dz*r*.165,mid[1]-.055,mid[2]+dx*r*.165)
            b = (mid[0]+dz*r*.165,mid[1]-.055,mid[2]-dx*r*.165)
            for triangle in ((start,a,mid),(mid,a,tip),(start,mid,b),(mid,tip,b)):
                m.tri(leaves,*triangle)
                m.tri(pale_leaf,*reversed(triangle))

    # The upper and lower terraces have perpendicular trellises, individual
    # stair doors, built-in seating and a planted end against the afternoon sun.
    for east, cx, cz, width, depth in ((False,-3.98,-1.20,3.54,2.68),(True,3.48,.51,3.73,3.10)):
        roof = (.36 if not east else 2.86)+3*storey
        lx,rx,fz,bz = cx-width/2,cx+width/2,cz-depth/2,cz+depth/2
        m.box(cedar,(cx,roof+.092,cz),(width+.21,.056,depth+.20))
        for j in range(round(depth/.29)):
            m.box(walnut,(cx,roof+.121,fz+.12+j*.29),(width+.19,.009,.012))
        for x in (lx,rx):
            for z in (fz,bz):
                m.box(green,(x,roof+1.21,z),(.107,2.20,.107))
                m.box(bronze,(x,roof+.168,z),(.171,.094,.17))
        high = roof+2.31
        if east:
            for x in (lx,rx):
                m.box(cedar,(x,high,cz),(.135,.237,depth+.37))
            for j in range(8):
                m.box(cedar,(cx,high+.169,fz-.13+j*(depth+.26)/7),
                      (width+.46,.17,.082))
        else:
            for z in (fz,bz):
                m.box(cedar,(cx,high,z),(width+.37,.237,.135))
            for j in range(9):
                m.box(cedar,(lx-.13+j*(width+.26)/8,high+.169,cz),
                      (.082,.17,depth+.46))
        m.box(biscuit,(cx-.72,roof+.356,bz-.34),(1.55,.47,.56))
        m.box(cedar,(cx-.72,roof+.615,bz-.34),(1.59,.065,.60))
        px = rx-.44
        m.box(bay_green,(px,roof+.338,bz-.35),(.68,.44,.63))
        m.box(shade,(px,roof+.565,bz-.35),(.59,.024,.54))
        agave(px,roof+.577,bz-.35,.46)
        hx,hz = (.77,3.78) if east else (-1.71,2.44)
        pz = hz-1.01
        m.box(rose if east else ochre,(hx,roof+1.21,hz),(1.93,2.29,2.02))
        m.profile(dark,[(hx-1.055,roof+2.353),(hx+1.055,roof+2.353),
                       (hx+1.055,roof+2.575),(hx-1.055,roof+2.436)],pz-.11,hz+1.12)
        m.box(bronze,(hx,roof+1.125,pz-.024),(1.08,2.12,.071))
        m.box(walnut,(hx,roof+1.105,pz-.066),(.948,2.035,.051))
        m.box(privacy,(hx,roof+1.51,pz-.101),(.70,.83,.03))
        m.box(brass,(hx+.34,roof+1.041,pz-.13),(.092,.036,.078))
        for q in range(4):
            m.box(bronze,(hx+.985,roof+1.88+q*.067,hz+.15),(.057,.035,.61))
