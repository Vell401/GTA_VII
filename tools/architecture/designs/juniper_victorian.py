from math import atan2, cos, degrees, hypot, pi, sin


TITLE = "Коттедж Juniper Steps"
CATEGORY = "Жильё"


def build(m):
    sage = m.mat("Sage clapboard", "#859f8b", .80, finish="wood")
    lap = m.mat("Bevelled siding edges", "#98ad96", .81)
    deep = m.mat("Bottle green joinery", "#405e53", .70)
    cream = m.mat("Ivory millwork", "#efdfbd", .66)
    ochre = m.mat("Honey ochre lining", "#c79a65", .65)
    coral = m.mat("Oxide red gable", "#a45c54", .79)
    scale = m.mat("Clay fishscale shingles", "#bf7965", .79)
    doorwood = m.mat("Oxblood front door", "#733f39", .52, finish="wood")
    stone = m.mat("Warm grey foundation", "#968b7a", .89, finish="concrete")
    tread = m.mat("Sandstone step nosing", "#c7b9a2", .86)
    slate = m.mat("Weathered blue slate", "#485a62", .82)
    ridge = m.mat("Slate capping", "#5a6c70", .76)
    dark = m.mat("Window reveals", "#344740", .72)
    glass = m.mat("Lower sash glass", "#456670", .23, .20)
    sky = m.mat("Upper sash glass", "#729596", .21, .19)
    brass = m.mat("Aged brass", "#b7995d", .37, .64)
    copper = m.mat("Weathered copper", "#697d72", .52, .43)
    brick = m.mat("Chimney brick", "#985f51", .86, finish="brick")
    leaves = m.mat("Window box foliage", "#476c4c", .90)
    blooms = m.mat("Geranium blooms", "#cd6759", .74)

    def surface(x, z, tx=1.0, tz=0.0):
        length = hypot(tx, tz)
        return x, z, tx / length, tz / length, degrees(atan2(-tz, tx))

    def point(face, u, y, out):
        x, z, tx, tz, _ = face
        return x + u * tx + out * tz, y, z + u * tz - out * tx

    def trim(material, face, u, y, out, w, h, d):
        m.box(material, point(face, u, y, out), (w, h, d), face[4])

    def sash(face, u, sill, w, h, lights=1):
        middle = sill + h / 2
        trim(dark, face, u, middle, .050, w + .09, h + .09, .12)
        trim(glass, face, u, middle, .115, w - .10, h - .10, .032)
        trim(sky, face, u, sill + h * .75, .137, w - .12, h * .46, .018)
        for side in (-1, 1):
            trim(cream, face, u + side * (w / 2 - .028), middle, .17, .087, h + .09, .12)
        trim(deep, face, u, sill - .060, .17, w + .23, .095, .23)
        trim(cream, face, u, sill + .010, .205, w + .28, .105, .29)
        trim(cream, face, u, sill + h, .17, w + .22, .143, .18)
        trim(ochre, face, u, sill + h + .092, .19, w + .30, .055, .23)
        trim(cream, face, u, middle + .015, .175, w - .08, .069, .069)
        for i in range(1, lights):
            trim(cream, face, u - w / 2 + i * w / lights, middle, .18, .082, h - .08, .096)
        for i in range(lights):
            trim(cream, face, u - w / 2 + (i + .5) * w / lights,
                 sill + h * .75, .162, .033, h * .47, .040)

    def plank(material, a, b, width, z0, z1):
        dx, dy = b[0] - a[0], b[1] - a[1]
        factor = width / (2 * hypot(dx, dy))
        ox, oy = -dy * factor, dx * factor
        m.profile(material, [(a[0] + ox, a[1] + oy), (b[0] + ox, b[1] + oy),
                             (b[0] - ox, b[1] - oy), (a[0] - ox, a[1] - oy)], z0, z1)

    left, right, front, rear = -4.05, 3.75, -4.20, 4.65
    cx, cz = (left + right) / 2, (front + rear) / 2
    lower = [(left, front), (.59, front), (.59, -2.94), (right, -2.94),
             (right, rear), (left, rear)]
    m.prism(stone, lower, .0, 1.23)
    m.prism(sage, lower, 1.23, 4.22)
    m.box(sage, (cx, 5.82, cz), (right - left, 3.20, rear - front))
    frontwall = surface(0, front)
    side = surface(right, 0, 0, 1)
    blindside = surface(left, 0, 0, -1)
    backwall = surface(0, rear, -1, 0)
    recess = surface(0, -2.94)
    runs = [(side, (-2.94 + rear) / 2, rear + 2.94, 1.23, 4.22),
            (side, cz, rear - front, 4.22, 7.42),
            (blindside, -cz, rear - front, 1.23, 7.42),
            (backwall, -cx, right - left, 1.23, 7.42),
            (frontwall, 2.17, 3.16, 4.22, 7.42),
            (recess, 2.17, 3.16, 1.23, 4.22)]
    for face, u, span, low, high in runs:
        for i in range(1, 34):
            y = 1.24 + i * .193
            if low + .05 < y < high - .05:
                trim(lap, face, u, y, .012, span, .031, .031)
    for face, u, w in [(side, cz, rear-front), (blindside, -cz, rear-front),
                        (backwall, -cx, right-left), (frontwall, 2.17, 3.16)]:
        trim(deep, face, u, 4.20, .039, w, .15, .12)
        trim(cream, face, u, 4.29, .080, w + .05, .075, .18)
    for x, z, bottom in [(left, front, 1.23), (left, rear, 1.23),
                         (right, rear, 1.23), (right, front, 4.22), (right, -2.94, 1.23)]:
        top = 4.21 if z == -2.94 else 7.38
        m.box(cream, (x, (bottom + top) / 2, z), (.16, top - bottom, .16))

    # Three exposed faces of the projecting two-storey bay.
    bay = [(-3.72,-4.12), (-3.72,-4.68), (-2.82,-5.57), (-.42,-5.57),
           (.48,-4.68), (.48,-4.12)]
    bx, bz = -1.62, -4.60
    def bay_layer(material, factor, lo, hi):
        m.prism(material, [(bx + (x-bx)*factor, bz + (z-bz)*factor) for x,z in bay], lo, hi)

    bay_layer(stone, 1.0, .0, 1.15)
    bay_layer(sage, 1.0, 1.15, 7.40)
    for material, factor, lo, hi in [
            (tread,1.042,1.07,1.18), (cream,1.028,1.18,1.30),
            (deep,1.032,4.02,4.15), (ochre,1.068,4.15,4.22),
            (cream,1.087,4.22,4.34), (deep,1.039,4.34,4.39),
            (deep,1.028,7.05,7.15), (ochre,1.060,7.15,7.23), (cream,1.092,7.23,7.40)]:
        bay_layer(material, factor, lo, hi)
    for index in (1, 2, 3):
        x0,z0 = bay[index]
        x1,z1 = bay[index+1]
        width = hypot(x1-x0,z1-z0)
        face = surface((x0+x1)/2, (z0+z1)/2, x1-x0, z1-z0)
        for sill, base in [(1.90,1.30), (4.91,4.39)]:
            sash(face, 0, sill, width - .29, 1.92, 2 if index == 2 else 1)
            for sign in (-1,1):
                trim(cream, face, sign*(width/2-.065), base+1.31, .092, .105, 2.62, .13)
            trim(deep, face, 0, base + .260, .051, width-.29, .31, .065)
            trim(lap, face, 0, base + .260, .094, width-.44, .197, .035)
            for u in ([0] if index != 2 else [-.51,.51]):
                m.quad(ochre, point(face,u-.155,base+.26,.120), point(face,u,base+.34,.120),
                       point(face,u+.155,base+.26,.120), point(face,u,base+.18,.120))
    bayfront = surface(bx,-5.57)
    trim(dark,bayfront,0,.57,.033,1.14,.36,.10)
    for u in (-.51,-.26,0,.26,.51):
        trim(copper,bayfront,u,.57,.101,.038,.34,.055)

    # A recessed vestibule behind turned porch posts and a bifurcated stone stoop.
    m.box(stone, (2.17,.60,-3.69), (3.16,1.20,1.51))
    m.box(tread, (2.17,1.205,-3.71), (3.24,.11,1.54))
    m.box(cream, (2.17,4.135,-3.59), (3.22,.16,1.34))
    for x in (.84,3.50):
        m.box(deep,(x,1.50,-4.04),(.37,.49,.37))
        m.box(cream,(x,1.78,-4.04),(.40,.105,.40))
        m.cyl(cream,(x,1.94,-4.04),.155,.24,12,.118)
        m.cyl(cream,(x,2.78,-4.04),.112,1.45,12,.095)
        m.cyl(ochre,(x,3.55,-4.04),.145,.11,12,.130)
        m.cyl(cream,(x,3.73,-4.04),.100,.26,12,.174)
        m.box(cream,(x,3.95,-4.04),(.40,.20,.40))
        inward = 1 if x < 2 else -1
        bracket = [(0,4.03),(.67,4.03),(.63,3.93),(.43,3.91),(.30,3.80),
                   (.24,3.61),(.12,3.58),(0,3.65)]
        m.profile(ochre, [(x+u*inward,y) for u,y in bracket], -4.145,-3.99)
    trim(deep,recess,2.13,2.53,.038,1.52,2.55,.13)
    trim(doorwood,recess,2.13,2.37,.124,1.10,2.22,.10)
    for u in (1.51,2.75):
        trim(cream,recess,u,2.55,.15,.13,2.62,.16)
    trim(cream,recess,2.13,3.84,.17,1.54,.15,.19)
    trim(sky,recess,2.13,3.65,.145,1.11,.225,.07)
    trim(ochre,recess,2.13,3.49,.18,1.18,.076,.085)
    trim(brass,recess,2.13,2.77,.185,.77,.94,.06)
    trim(glass,recess,2.13,2.77,.222,.665,.831,.027)
    trim(cream,recess,2.13,2.77,.243,.034,.82,.036)
    for u in (1.89,2.37):
        trim(coral,recess,u,1.79,.187,.36,.67,.055)
        trim(doorwood,recess,u,1.79,.225,.25,.55,.033)
    trim(brass,recess,2.55,2.24,.23,.074,.15,.09)
    trim(deep,recess,3.12,2.64,.080,.41,.30,.095)
    m.sign("27", point(recess,3.12,2.64,.138), .31,.19, color="#f0ddba")
    m.box(brass,(2.13,3.94,-3.55),(.12,.27,.12))
    m.cyl(ochre,(2.13,3.75,-3.55),.15,.22,6,.12)
    m.cyl(deep,(2.13,3.60,-3.55),.08,.085,6,.16)
    m.box(stone,(2.18,.33,-5.83),(1.60,.66,1.05))
    m.box(tread,(2.18,.69,-5.83),(1.68,.06,1.085))
    for direction in (-1,1):
        for i in range(3):
            x = 2.18 + direction*(.80 + (2.5-i)*.30)
            h = (i+1)*.18
            m.box(stone,(x,h/2,-5.83),(.302,h,1.05))
            m.box(tread,(x,h-.023,-5.83),(.336,.046,1.088))
    for i in range(3):
        z, h = -5.18 + i*.285, .90+i*.18
        m.box(stone,(2.18,h/2,z),(1.60,h,.286))
        m.box(tread,(2.18,h-.024,z),(1.68,.048,.314))

    def rail(a,b,divisions):
        def raised(p,h):
            return (p[0],p[1]+h,p[2])
        m.beam(deep,raised(a,.84),raised(b,.84),.094,.10)
        m.beam(cream,raised(a,.22),raised(b,.22),.06,.062)
        for i in range(1,divisions):
            t=i/divisions
            p=tuple(v+(w-v)*t for v,w in zip(a,b))
            m.box(cream,raised(p,.51),(.065,.61,.065))

    def newel(p):
        x,y,z=p
        m.box(cream,(x,y+.43,z),(.15,.86,.15))
        m.box(deep,(x,y+.865,z),(.20,.095,.20))
        m.cyl(ochre,(x,y+.948,z),.106,.084,4,.048)

    for x,outer in [(1.42,.54),(2.94,3.82)]:
        foot,shoulder=(outer,.18,-6.29),(x,.72,-6.29)
        rail(foot,shoulder,4)
        newel(foot)
        newel(shoulder)
        landing,porch=(x,.72,-5.34),(x,1.26,-4.42)
        rail(landing,porch,4)
        newel(landing)
        newel(porch)
    rail((1.42,.72,-6.29),(2.94,.72,-6.29),6)
    rail((3.60,1.26,-4.40),(3.60,1.26,-3.00),6)
    newel((3.60,1.26,-4.40))

    sash(frontwall,2.18,4.95,1.95,1.89,2)
    for z in (-2.65,.14,2.90):
        sash(side,z,4.96,1.24 if z < 2 else 1.52,1.76)
    sash(side,-.85,1.91,1.48,1.73,2)
    for z in (-2.45,.43,3.12):
        sash(blindside,-z,4.97,1.12,1.71)
    for z in (-1.57,2.30):
        sash(blindside,-z,1.96,1.25,1.66)
    for x in (-2.52,.04,2.59):
        sash(backwall,-x,4.95,1.24,1.73)
    sash(backwall,2.52,1.95,1.34,1.70)
    sash(backwall,-2.64,2.20,.94,1.42)

    # Bracketed dining-room oriel and the back kitchen landing.
    m.box(deep,(3.99,2.86,2.03),(.50,1.93,2.03))
    m.box(cream,(4.02,1.92,2.03),(.59,.16,2.16))
    oriel=surface(4.24,2.03,0,1)
    sash(oriel,0,2.15,1.72,1.46,2)
    for z in (1.18,2.88):
        m.beam(ochre,(3.78,1.45,z),(4.20,1.88,z),.12,.13)
    m.profile(copper,[(3.73,4.17),(4.42,3.89),(4.42,3.79),(3.73,4.04)],.87,3.19)
    trim(cream,backwall,-.29,2.38,.096,1.19,2.30,.14)
    trim(deep,backwall,-.29,2.36,.181,1.00,2.13,.089)
    trim(sky,backwall,-.29,2.69,.242,.70,.97,.050)
    trim(cream,backwall,-.29,2.69,.282,.043,.96,.036)
    m.box(stone,(.29,.58,5.13),(1.41,1.16,.98))
    m.box(tread,(.29,1.19,5.13),(1.46,.11,1.02))
    for i in range(6):
        h=(6-i)*.177
        x=-.56-i*.27
        m.box(tread,(x,h/2,5.13),(.278,h,.93))
    rail((-.37,1.24,5.58),(.94,1.24,5.58),5)
    rail((-2.04,.18,5.55),(-.37,1.24,5.55),6)
    newel((.94,1.24,5.58))
    newel((-.37,1.24,5.58))
    for z in (-1.78,.52,3.89):
        trim(dark,side,z,.57,.038,.65,.32,.082)
        for i in (-1,0,1):
            trim(copper,side,z,.57+i*.093,.085,.60,.037,.044)
    # A window box marks the rooms over the shaded front entrance.
    trim(doorwood,frontwall,2.18,4.76,.25,1.83,.24,.31)
    trim(ochre,frontwall,2.18,4.89,.26,1.89,.065,.35)
    for i in range(8):
        x=1.42+i*.214
        m.cyl(leaves,(x,4.945,-4.45),.152,.17,7,.120)
        if i % 3 != 1:
            m.cyl(blooms,(x+.035,5.039,-4.48),.075,.060,7,.064)

    # Hipped main roof, crossed by a full-depth gable over the bay.
    w, d = right-left, rear-front
    m.box(deep,(cx,7.375,cz),(w+.23,.17,d+.23))
    m.box(cream,(cx,7.49,cz),(w+.52,.16,d+.53))
    m.box(slate,(cx,7.60,cz),(w+.65,.12,d+.67))
    fl=(left-.325,7.66,front-.335)
    fr=(right+.325,7.66,front-.335)
    bl=(left-.325,7.66,rear+.335)
    br=(right+.325,7.66,rear+.335)
    rf=(cx,9.77,-1.48)
    rb=(cx,9.77,1.96)
    m.tri(slate,fl,rf,fr)
    m.quad(slate,fr,rf,rb,br)
    m.tri(slate,br,rb,bl)
    m.quad(slate,bl,rb,rf,fl)
    for a,b in [(fl,rf),(fr,rf),(br,rb),(bl,rb),(rf,rb)]:
        m.beam(ridge,a,b,.105,.088)
    for j in range(1,9):
        t=j/10
        front_left=tuple(v+(v2-v)*t for v,v2 in zip(fl,rf))
        front_right=tuple(v+(v2-v)*t for v,v2 in zip(fr,rf))
        back_right=tuple(v+(v2-v)*t for v,v2 in zip(br,rb))
        m.beam(ridge,front_left,front_right,.033,.026)
        m.beam(ridge,front_right,back_right,.033,.026)
    for i in range(18):
        z=front+.18+i*.492
        for x in (left-.072,right+.072):
            m.box(cream,(x,7.255,z),(.23,.18,.135))
    for i in range(16):
        m.box(cream,(left+.20+i*.49,7.255,rear+.07),(.13,.18,.23))

    half, base, peak, end = 2.43, 7.43, 10.18, -5.53
    m.profile(coral,[(bx-half,base),(bx+half,base),(bx,peak)],end,-.54)
    m.box(cream,(bx,7.415,-4.89),(5.08,.17,1.55))
    m.box(deep,(bx,7.475,-5.575),(4.89,.115,.12))
    m.box(ochre,(bx,7.55,-5.588),(4.75,.070,.13))
    for i in range(8):
        y=base+.23+i*.292
        available=half*(peak-y-.17)/(peak-base)-.12
        for j in range(-6,7):
            u=(j+(i%2)*.5)*.381
            if abs(u)+.183 > available:
                continue
            x=bx+u
            outline=[(x-.179,y+.16),(x+.179,y+.16),(x+.179,y+.035),
                     (x+.106,y-.040),(x,y-.068),(x-.106,y-.040),(x-.179,y+.035)]
            m.profile(scale if (i+j)%3 else coral,outline,end-.030,end-.005)
    for sign in (-1,1):
        a=(bx+sign*(half+.10),base-.008)
        b=(bx,peak+.090)
        plank(slate,a,b,.214,end-.14,-.42)
        plank(deep,a,b,.296,end-.174,end-.13)
        plank(cream,a,b,.225,end-.233,end-.17)
        dx,dy=b[0]-a[0],b[1]-a[1]
        length=hypot(dx,dy)
        ux,uy=dx/length,dy/length
        for i in range(7):
            t=.11+i*.125
            x,y=a[0]+t*dx,a[1]+t*dy
            diamond=[(x-.145*ux,y-.145*uy),(x-.059*uy,y+.059*ux),
                     (x+.145*ux,y+.145*uy),(x+.059*uy,y-.059*ux)]
            m.profile(coral if i%2==0 else ochre,diamond,end-.249,end-.232)
        m.beam(ochre,(bx+sign*1.73,6.94,-4.98),(bx+sign*2.28,7.32,-5.44),.15,.15)
        m.cyl(ochre,(a[0],7.28,end-.16),.10,.25,8,.121)
    # The wheel window is genuinely recessed inside two concentric castings.
    oy=8.61
    def arc(radius,angle):
        return bx+radius*cos(angle),oy+radius*sin(angle)
    circle=[arc(.427,i*pi/16) for i in range(32)]
    m.profile(glass,circle,end-.093,end-.036)
    for outer,inner,z0,z1,material in [
            (.565,.435,end-.188,end-.035,cream),(.447,.411,end-.139,end-.094,ochre)]:
        for i in range(24):
            a,b=i*pi/12,(i+1)*pi/12
            m.profile(material,[arc(outer,a),arc(outer,b),arc(inner,b),arc(inner,a)],z0,z1)
    for i in range(4):
        angle=i*pi/4
        plank(cream,arc(.414,angle),arc(.414,angle+pi),.036,end-.125,end-.094)
    m.box(deep,(bx,peak+.103,(end-.14-.42)/2),(.151,.123,-.42-end+.14))
    m.cyl(cream,(bx,peak+.230,end-.17),.106,.36,10,.080)
    m.cyl(ochre,(bx,peak+.470,end-.17),.089,.23,10,.010)
    m.box(brick,(2.03,8.72,2.18),(.64,2.65,.94))
    m.box(ochre,(2.03,9.86,2.18),(.72,.12,1.03))
    m.box(brick,(2.03,10.02,2.18),(.78,.21,1.09))
    for z in (1.98,2.41):
        m.cyl(coral,(2.03,10.26,z),.155,.29,12,.124)
        m.cyl(ochre,(2.03,10.421,z),.159,.062,12)
        m.cyl(dark,(2.03,10.455,z),.104,.015,12)
    m.cyl(copper,(3.89,3.69,4.42),.052,7.13,10)
    m.beam(copper,(3.89,7.22,4.42),(4.04,7.44,4.42),.097,.097)
