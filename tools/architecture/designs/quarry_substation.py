"""Quarry Line's 1931 traction substation, municipal entrance and open switch court."""

from math import atan2, cos, degrees, hypot, pi, sin, tau


TITLE = "Подстанция Quarry Line"
CATEGORY = "Инфраструктура"


class Elevation:
    """Distances along a wall, above its datum and out from its street face."""

    def __init__(self, model, start, end):
        self.m = model
        self.x, self.z = start
        dx, dz = end[0] - self.x, end[1] - self.z
        self.length = hypot(dx, dz)
        self.dx, self.dz = dx / self.length, dz / self.length
        self.yaw = degrees(atan2(-dz, dx))

    def point(self, along, y, out):
        return (self.x + along*self.dx + out*self.dz, y,
                self.z + along*self.dz - out*self.dx)

    def block(self, material, a, b, low, high, inner, outer):
        if b <= a or high <= low:
            return
        self.m.box(material, self.point((a+b)/2, (low+high)/2, (inner+outer)/2),
                   (b-a, high-low, outer-inner), self.yaw)

    def line(self, material, a, b, width, depth=None):
        self.m.beam(material, self.point(*a), self.point(*b), width, depth)


def build(m):
    brick = m.mat("Sienna pressed traction brick", "#ae674d", .87, finish="brick")
    clinker = m.mat("Purple brown paving clinker", "#734e44", .90, finish="brick")
    red = m.mat("Red ochre shaped terra cotta", "#b96e4e", .70)
    biscuit = m.mat("Biscuit architectural faience", "#e7c89e", .53, .035)
    glaze = m.mat("Deep jade ceramic", "#2d726b", .29, .13)
    celadon = m.mat("Salt green glazed edging", "#76a69a", .35, .10)
    gold = m.mat("Honey ochre glazed relief", "#deb16c", .39, .13)
    stone = m.mat("Sand aggregate cast stone", "#bcae97", .83, finish="concrete")
    slab = m.mat("Switch yard concrete", "#a9a59a", .90, finish="concrete")
    tar = m.mat("Bitumen and gravel", "#625e57", .90, finish="concrete")
    bronze = m.mat("Blackened gate bronze", "#384944", .46, .42)
    edge = m.mat("Weathered bronze edges", "#7d8069", .43, .45)
    brass = m.mat("Worn brass door furniture", "#bd925d", .33, .57)
    glass = m.mat("Sea blue factory glazing", "#64898a", .23, .21)
    pale = m.mat("Opal wired factory glazing", "#a1b5a7", .28, .15)
    petrol = m.mat("Deep teal machinery enamel", "#416b65", .48, .29)
    iron = m.mat("Shadowed cast iron", "#3c5151", .61, .32)
    copper = m.mat("Weathered copper housings", "#8d6551", .48, .41)
    roof = m.mat("Patinated copper roofing", "#648c81", .52, .33)
    chalk = m.mat("Ivory glazed porcelain", "#e6dac0", .27, .07)
    oxblood = m.mat("Oxblood glazed porcelain", "#965b47", .30, .10)
    lamp = m.mat("Warm ribbed opal glass", "#f7d8a1", .32, .03, .31)

    left, right, front, rear = -13.55, 1.65, -6.90, 8.86
    cx = (left+right)/2
    street = Elevation(m, (left,front), (right,front))
    court = Elevation(m, (right,front), (right,rear))
    back = Elevation(m, (right,rear), (left,rear))
    west = Elevation(m, (left,rear), (left,front))

    def footprint(x, z, width, depth, cut):
        a, b = width/2, depth/2
        return [(x+u,z+v) for u,v in ((-a+cut,-b), (a-cut,-b), (a,-b+cut),
                (a,b-cut), (a-cut,b), (-a+cut,b), (-a,b-cut), (-a,-b+cut))]

    def shell(face, holes, height):
        """Build masonry around actual openings; window and door planes sit behind it."""
        cursor = 0
        for u,w,y0,y1 in holes:
            a, b = u-w/2, u+w/2
            face.block(brick,cursor,a,.36,height,-.41,0)
            face.block(brick,a,b,.36,y0,-.41,0)
            face.block(brick,a,b,y1,height,-.41,0)
            cursor = b
        face.block(brick,cursor,face.length,.36,height,-.41,0)
        cursor = 0
        for u,w,y0,_ in holes:
            if y0 < .65:
                face.block(clinker,cursor,u-w/2,.27,.68,-.08,.075)
                cursor = u+w/2
        face.block(clinker,cursor,face.length,.27,.68,-.08,.075)

    def window(face, opening, columns=3, rows=4):
        u,w,y0,y1 = opening
        a,b = u-w/2,u+w/2
        face.block(glass,a,b,y0,y1,-.38,-.32)
        for i in range(columns):
            lo,hi = a+i*w/columns,a+(i+1)*w/columns
            face.block(pale,lo+.033,hi-.033,y1-(y1-y0)/rows+.035,y1-.043,-.32,-.308)
            if i < columns-1:
                face.block(bronze,hi-.034,hi+.034,y0,y1,-.33,-.20)
        for j in range(1,rows):
            y = y0+(y1-y0)*j/rows
            width = .11 if j == rows-1 else .068
            face.block(bronze,a,b,y-width/2,y+width/2,-.33,-.195)
        for s in (a,b):
            face.block(bronze,s-.066,s+.066,y0-.04,y1+.045,-.38,-.13)
        for y in (y0,y1):
            face.block(bronze,a,b,y-.055,y+.055,-.36,-.13)
        face.block(biscuit,a-.16,b+.16,y0-.18,y0-.035,-.095,.20)
        face.block(red,a-.10,b+.10,y1+.015,y1+.19,-.045,.085)

    def door(face, opening, public=False):
        u,w,y0,y1 = opening
        a,b = u-w/2,u+w/2
        face.block(bronze,a,b,y0,y1,-.52,-.43)
        count = 2 if w > 1.72 else 1
        for i in range(count):
            s = a+w*(i+.5)/count
            half = w/(2*count)-.057
            face.block(petrol,s-half,s+half,y0+.065,y1-.09,-.434,-.39)
            face.block(iron,s-half+.075,s+half-.075,y0+.37,y0+1.00,-.39,-.35)
            face.block(glaze,s-half+.12,s+half-.12,y0+.42,y0+.94,-.35,-.335)
            face.block(bronze,s-half+.075,s+half-.075,y0+1.16,y1-.29,-.39,-.33)
            face.block(pale if public else glass,s-half+.13,s+half-.13,
                       y0+1.22,y1-.35,-.33,-.314)
            if public:
                face.block(bronze,s-.025,s+.025,y0+1.20,y1-.31,-.316,-.282)
            handle = s+(half-.13)*(1 if i == 0 else -1)
            face.block(brass,handle-.048,handle+.048,y0+.94,y0+1.16,-.33,-.265)
            face.block(brass,s-half+.035,s+half-.035,y0+.09,y0+.21,-.392,-.365)
        face.block(stone,a-.13,b+.13,y0-.09,y0,-.56,.25)

    def coping(face, height):
        face.block(brick,0,face.length,height-.03,height+.20,-.31,.015)
        face.block(biscuit,-.055,face.length+.055,height+.20,height+.30,-.34,.08)
        face.block(glaze,0,face.length,height-.27,height-.14,-.024,.065)

    # Converter hall with deeply set industrial lights and a human-scale public vestibule.
    street_holes = [(2.90,3.54,1.62,6.42), (7.60,2.18,.36,3.14), (12.30,3.54,1.62,6.42)]
    east_holes = [(2.05,2.10,1.72,6.30), (5.66,1.40,.36,2.95),
                  (9.74,2.35,4.40,6.53), (13.58,2.25,1.72,6.30)]
    back_holes = [(2.83,3.12,.36,3.56),(7.53,2.36,2.04,6.15),(12.47,2.36,2.04,6.15)]
    west_holes = [(2.12+3.83*i,2.18,1.81,6.39) for i in range(4)]
    m.box(stone,(cx,.18,(front+rear)/2),(right-left+.16,.36,rear-front+.16))
    for face,holes in ((street,street_holes),(court,east_holes),(back,back_holes),(west,west_holes)):
        shell(face,holes,7.77)
        if face is not street:
            coping(face,7.78)
        for opening in holes:
            if opening[2] < .6:
                door(face,opening,face is street)
            elif face is court and opening == east_holes[2]:
                u,w,y0,y1 = opening
                face.block(iron,u-w/2,u+w/2,y0,y1,-.34,-.24)
                for j in range(6):
                    face.block(edge,u-w/2+.065,u+w/2-.065,y0+.31*j+.11,y0+.31*j+.20,-.24,-.16)
            else:
                window(face,opening,3 if face is street else 2,4 if face is not back else 3)
    for face,locations in ((court,(.48,3.85,7.60,11.67,15.25)),
                           (back,(.49,5.08,9.96,14.70)),(west,(.45,4.03,7.93,11.65,15.32))):
        for u in locations:
            face.block(brick,u-.23,u+.23,.55,7.79,-.08,.18)
            face.block(clinker,u-.29,u+.29,.37,1.13,-.04,.23)
            face.block(red,u-.31,u+.31,6.66,6.90,-.04,.23)
            face.block(biscuit,u-.31,u+.31,7.38,7.58,-.06,.245)
    for face,u in ((west,4.41),(west,12.06),(back,9.49)):
        face.line(copper,(u,.58,.20),(u,6.96,.20),.10)
        face.line(copper,(u,6.96,.20),(u,7.48,.33),.10)
        for y in (1.3,4.3,6.7):
            face.block(edge,u-.11,u+.11,y,y+.075,-.01,.26)

    # Stepped brick attics with thick returns and fired ceramic coping at each setback.
    half_steps = [(0,12.06),(.92,12.06),(.92,11.75),(1.34,11.75),(1.34,11.39),
                  (1.75,11.39),(1.75,10.88),(2.12,10.88),(2.12,10.17),(2.47,10.17),
                  (2.47,9.20),(2.78,9.20),(2.78,8.48),(6.63,8.48),(6.63,8.73),(7.60,8.73)]
    def stepped_top(points, z0, z1, material):
        top = [(cx-x,y) for x,y in reversed(points[1:])] + [(cx+x,y) for x,y in points]
        m.profile(material,[(top[0][0],7.74),(top[-1][0],7.74)]+list(reversed(top)),z0,z1)
        for (x,y),(xx,yy) in zip(top,top[1:]):
            if xx > x:
                m.box(biscuit,((x+xx)/2,y+.053,(z0+z1)/2),(xx-x+.036,.106,z1-z0+.12))
    stepped_top(half_steps,front-.26,front+.18,brick)
    inner_steps = [(0,11.72),(1.05,11.72),(1.05,11.16),(1.64,11.16),
                   (1.64,10.19),(2.06,10.19),(2.06,9.31),(2.42,9.31)]
    stepped_top(inner_steps,front+.19,-4.88,red)

    def front_relief(mat, outline, inner, outer):
        m.profile(mat,[(cx+x,y) for x,y in outline],front-outer,front-inner)

    for sign in (-1,1):
        for offset,span,top in ((7.14,.91,8.73),(2.56,.62,9.20),(1.98,.49,10.17)):
            u = 7.60+sign*offset
            street.block(red,u-span/2,u+span/2,.68,top-.12,-.07,.28)
            street.block(clinker,u-span/2-.08,u+span/2+.08,.28,1.15,-.065,.36)
            street.block(biscuit,u-span/2-.06,u+span/2+.06,1.16,1.36,-.01,.34)
            street.block(biscuit,u-span/2-.055,u+span/2+.055,top-.16,top+.075,-.015,.37)
            for du in (-span*.25,span*.25):
                street.block(biscuit,u+du-.048,u+du+.048,2.13,top-.35,.266,.345)
        u = 7.60+sign*4.70
        street.block(glaze,u-1.80,u+1.80,.72,1.41,-.03,.095)
        street.block(gold,u-1.86,u+1.86,.75,.82,-.01,.134)
        for j in range(6):
            base = u-1.66+j*.55
            street.line(celadon,(base,.91,.115),(base+.24,1.22,.115),.075,.050)
            street.line(celadon,(base+.24,1.22,.115),(base+.48,.91,.115),.075,.050)
        street.block(glaze,u-1.88,u+1.88,6.74,7.86,-.018,.085)
        street.block(biscuit,u-1.91,u+1.91,7.81,7.98,-.025,.17)
        for dx in (-1.47,-.98,-.49,0,.49,.98,1.47):
            length = .35+.39*(1-abs(dx)/1.47)
            street.block(celadon,u+dx-.09,u+dx+.09,6.84,6.84+length,.085,.15)
        # Receding jambs leave the bronze doors a full metre behind the front arris.
        for du,w,y0,y1,d in ((1.61,.39,.70,4.96,.68),(1.34,.23,.55,3.81,.48),
                              (1.15,.16,.37,3.41,.22)):
            center = 7.6+sign*du
            street.block(biscuit,center-w/2,center+w/2,y0,y1,-.37,d)
        u = 7.60+sign*1.63
        street.block(glaze,u-.19,u+.19,.30,1.33,.16,.73)
        street.block(bronze,u-.15,u+.15,2.17,2.91,.66,.82)
        street.block(lamp,u-.09,u+.09,2.26,2.80,.82,.91)
        for y in (2.28,2.48,2.69):
            street.block(brass,u-.115,u+.115,y,y+.035,.86,.932)
    for w,y0,y1,d in ((2.42,3.15,3.38,.22),(2.88,3.38,3.62,.49),(3.80,3.62,3.89,.70)):
        street.block(biscuit,7.60-w/2,7.60+w/2,y0,y1,-.36,d)
    street.block(glaze,5.74,9.46,3.90,4.74,.01,.62)
    street.block(gold,5.72,9.48,4.72,4.81,-.02,.68)
    m.sign("QUARRY LINE",street.point(7.60,4.32,.633),3.37,.45,color="#ffe6ad")
    m.sign("TRACTION SUBSTATION",street.point(7.60,3.756,.709),2.90,.155,color="#3d524a")
    for j in range(3):
        z0 = -8.54+.34*j
        m.box(stone,(cx,.056+.115*j,(z0-6.46)/2),(3.83-.11*j,.112,-6.46-z0))
        m.box(biscuit,(cx,.10+.115*j,z0+.031),(3.85-.11*j,.040,.075))

    # A molded wing-wheel cartouche bears the face and pilot of an interurban car.
    front_relief(glaze,[(-1.72,4.92),(1.72,4.92),(1.72,8.99),(1.37,9.32),
                        (1.37,10.12),(.85,10.12),(.85,10.50),(-.85,10.50),
                        (-.85,10.12),(-1.37,10.12),(-1.37,9.32),(-1.72,8.99)],-.015,.39)
    for dx in (-1.07,-.73,-.37,0,.37,.73,1.07):
        h = .60+(1-abs(dx)/1.07)*.67
        street.block(celadon,7.60+dx-.058,7.60+dx+.058,5.12,5.12+h,.37,.455)
    for dx,height in ((-.79,11.48),(-.40,11.79),(0,11.98),(.40,11.79),(.79,11.48)):
        u = 7.6+dx
        street.block(biscuit,u-.09,u+.09,9.30,height,.24,.46)
        street.block(gold,u-.046,u+.046,9.45,height-.12,.46,.49)
    medallion_y = 8.09
    def disc(mat,x,y,r,d0,d1,sides=28):
        front_relief(mat,[(x+r*cos(tau*j/sides),y+r*sin(tau*j/sides)) for j in range(sides)],d0,d1)
    for s in (-1,1):
        for j,reach in enumerate((1.50,1.82,2.06)):
            y = medallion_y-.46+.256*j
            front_relief(gold,[(s*.88,y),(s*(reach-.21),y+.015),(s*reach,y+.19),
                               (s*.90,y+.17)],.43,.585)
    disc(biscuit,0,medallion_y,1.17,.37,.56)
    disc(gold,0,medallion_y,1.055,.56,.615)
    disc(glaze,0,medallion_y,.925,.615,.645)
    front_relief(biscuit,[(-.54,7.78),(-.45,7.61),(.45,7.61),(.54,7.78),
                          (.54,8.43),(.36,8.59),(-.36,8.59),(-.54,8.43)],.645,.70)
    for dx in (-.22,.22):
        street.block(glaze,7.60+dx-.156,7.60+dx+.156,8.00,8.35,.70,.725)
    disc(gold,0,7.81,.080,.70,.74,12)
    for s in (-1,1):
        street.line(biscuit,(7.60+s*.32,7.65,.67),(7.60+s*.63,7.46,.67),.081,.067)
    street.line(gold,(7.36,8.61,.66),(7.66,8.79,.66),.052)
    street.line(gold,(7.66,8.79,.66),(7.82,8.74,.66),.052)
    m.sign("1931",street.point(7.60,6.81,.402),.91,.28,color="#e9c88d")

    # A hipped, copper-roofed daylight monitor runs the length of the converter hall.
    def upper_face(mat, vertices):
        area = sum(p[0]*q[2]-q[0]*p[2] for p,q in zip(vertices,vertices[1:]+vertices[:1]))
        if area > 0:
            vertices = list(reversed(vertices))
        (m.tri if len(vertices)==3 else m.quad)(mat,*vertices)
        return vertices

    def hip_roof(x,z,w,d,eave,rise,hip):
        a,b = w/2,d/2
        nw,ne,se,sw = ((x-a,eave,z-b),(x+a,eave,z-b),(x+a,eave,z+b),(x-a,eave,z+b))
        n,s = (x,eave+rise,z-b+hip),(x,eave+rise,z+b-hip)
        m.box(roof,(x,eave-.07,z),(w,.14,d))
        for verts in ([nw,ne,n],[ne,se,s,n],[sw,s,se],[nw,n,s,sw]):
            upper_face(roof,verts)
        for p,q in ((nw,n),(ne,n),(sw,s),(se,s),(n,s)):
            m.beam(edge,p,q,.076)
        for j in range(1,9):
            zz = n[2]+(s[2]-n[2])*j/9
            for xx in (x-a,x+a):
                m.beam(roof,(xx,eave+.033,zz),(x,eave+rise+.033,zz),.051)

    m.box(tar,(cx,7.665,(front+rear)/2),(15.01,.19,15.55))
    mon_z0,mon_z1 = -4.40,7.57
    m.box(iron,(cx,8.50,(mon_z0+mon_z1)/2),(5.32,1.54,mon_z1-mon_z0))
    for x,dx in ((cx-2.66,-1),(cx+2.66,1)):
        for j in range(8):
            z = mon_z0+.805+1.48*j
            m.box(pale if j%3 else glass,(x+dx*.022,8.58,z),(.066,.84,1.31))
            m.box(bronze,(x+dx*.072,8.58,z),(.069,.052,1.32))
        for y in (8.02,9.10):
            m.box(edge,(x,y,(mon_z0+mon_z1)/2),(.19,.12,mon_z1-mon_z0+.12))
    hip_roof(cx,(mon_z0+mon_z1)/2,5.93,mon_z1-mon_z0+.56,9.40,1.06,1.62)

    # The low switch house anchors the free end of the gallery across the vehicle port.
    ax0,ax1,az0,az1 = 9.72,13.50,1.32,8.86
    sx,sz = (ax0+ax1)/2,(az0+az1)/2
    annex_faces = [Elevation(m,a,b) for a,b in (
        ((ax0,az0),(ax1,az0)),((ax1,az0),(ax1,az1)),
        ((ax1,az1),(ax0,az1)),((ax0,az1),(ax0,az0)))]
    openings = [[(1.89,2.11,1.48,4.51)],[(1.94,1.50,1.65,4.43),(5.72,1.28,.36,2.80)],
                [(1.89,2.18,1.76,4.42)],[(2.13,1.42,.36,2.86)]]
    m.box(stone,(sx,.18,sz),(ax1-ax0+.17,.36,az1-az0+.16))
    for i,(face,holes) in enumerate(zip(annex_faces,openings)):
        shell(face,holes,5.45)
        coping(face,5.47)
        for hole in holes:
            if hole[2] < 1:
                door(face,hole)
            elif i == 0:
                u,w,y0,y1 = hole
                face.block(iron,u-w/2,u+w/2,y0,y1,-.32,-.22)
                for j in range(9):
                    face.block(petrol,u-w/2+.052,u+w/2-.052,y0+.20+.31*j,y0+.34+.31*j,-.23,-.076)
                face.block(biscuit,u-w/2-.14,u+w/2+.14,y0-.16,y0-.02,-.11,.16)
            else:
                window(face,hole,2,3)
        for u in (.29,face.length-.29):
            face.block(red,u-.19,u+.19,.49,5.65,-.04,.16)
            face.block(biscuit,u-.24,u+.24,5.59,5.78,-.05,.21)
    m.box(tar,(sx,5.44,sz),(3.54,.18,7.31))
    m.box(brick,(sx,6.08,2.67),(3.67,1.27,2.50))
    m.box(biscuit,(sx,6.74,2.67),(3.84,.17,2.67))
    m.box(glaze,(sx,6.89,2.67),(3.38,.19,2.19))
    m.box(biscuit,(sx,7.045,2.67),(2.93,.16,1.77))
    m.box(roof,(sx,7.152,2.67),(2.69,.105,1.55))
    for dx in (-1.34,-.67,0,.67,1.34):
        m.box(celadon,(sx+dx,6.01,az0+.04),(.15,.64,.20))

    # The two trusses have open webs; an uninterrupted van lane passes below the deck.
    gx0,gx1,gz0,gz1 = 1.46,9.91,1.49,3.96
    gx,gz = (gx0+gx1)/2,(gz0+gz1)/2
    m.box(iron,(gx,4.405,gz),(gx1-gx0,.15,gz1-gz0))
    for z in (gz0,gz1):
        m.box(petrol,(gx,4.25,z),(gx1-gx0,.32,.13))
        for y in (4.105,4.45,6.42):
            m.box(edge,(gx,y,z),(gx1-gx0+.055,.087,.23))
        for j in range(5):
            x = gx0+(gx1-gx0)*j/4
            m.box(petrol,(x,5.45,z),(.135,1.96,.15))
            if j < 4:
                xx = x+(gx1-gx0)/4
                y,yy = (4.49,6.37) if j%2==0 else (6.37,4.49)
                m.beam(petrol,(x,y,z),(xx,yy,z),.14,.14)
            if j in (1,2,3):
                m.box(gold,(x,4.43,z),(.20,.17,.19))
    for j in range(7):
        x = gx0+j*(gx1-gx0)/6
        m.box(petrol,(x,4.25,gz),(.135,.21,gz1-gz0))
        m.box(iron,(x,6.38,gz),(.102,.13,gz1-gz0))
        if j in (1,3,5):
            m.box(iron,(x,4.87,gz),(.125,.80,.15))
            m.box(edge,(x,5.16,gz),(.14,.11,1.53))
    for j in range(3):
        z = gz-.54+.52*j
        m.beam(copper if j!=1 else roof,(gx0,5.28,z),(gx1,5.28,z),.145,.145)
    # Shallow double pitch and folded eaves show the thickness from below.
    ex0,ex1,ez0,ez1 = gx0-.08,gx1+.08,gz0-.26,gz1+.26
    for ze in (ez0,ez1):
        low0,low1 = (ex0,6.56,ze),(ex1,6.56,ze)
        high0,high1 = (ex0,6.86,gz),(ex1,6.86,gz)
        top = upper_face(roof,[low0,low1,high1,high0])
        soffit = [(x,y-.105,z) for x,y,z in top]
        m.quad(iron,*reversed(soffit))
        for i in range(4):
            m.quad(roof,soffit[i-1],soffit[i],top[i],top[i-1])
        m.box(roof,(gx,6.49,ze),(ex1-ex0,.15,.13))
        for j in range(8):
            x = ex0+.12+j*(ex1-ex0-.24)/7
            m.beam(edge,(x,6.58,ze),(x,6.88,gz),.048)
    m.box(copper,(gx,6.88,gz),(ex1-ex0,.09,.13))
    for x in (ex0,ex1):
        m.beam(roof,(x,6.52,ez0),(x,6.81,gz),.13)
        m.beam(roof,(x,6.81,gz),(x,6.52,ez1),.13)
    m.sign("SERVICE PORT", (gx,4.26,gz0-.073), 1.62,.20,color="#f7db92")

    # Oil tank lids, porcelain skirts and conservator drums are separate cast profiles.
    def lathe(mat,x,z,y0,profile,sides=10):
        rings = [[(x+r*cos(tau*j/sides),y0+y,z+r*sin(tau*j/sides)) for j in range(sides)]
                 for y,r in profile]
        for low,high in zip(rings,rings[1:]):
            for j in range(sides):
                m.quad(mat,low[j-1],high[j-1],high[j],low[j])
        for j in range(1,sides-1):
            m.tri(mat,rings[0][0],rings[0][j],rings[0][j+1])
            m.tri(mat,rings[-1][0],rings[-1][j+1],rings[-1][j])

    def bushing(x,z,y,scale,skirts,material):
        m.cyl(iron,(x,y+.065*scale,z),.207*scale,.13*scale,10)
        ring = [(0,.143)]
        for j in range(skirts):
            h=.185*j
            ring.extend(((h+.085,.234),(h+.119,.239),(h+.174,.124)))
        ring.extend(((skirts*.185+.038,.102),(skirts*.185+.085,.090)))
        lathe(material,x,z,y+.12*scale,[(h*scale,r*scale) for h,r in ring])
        top = y+scale*(.12+skirts*.185+.085)
        m.cyl(brass,(x,top+.067*scale,z),.083*scale,.135*scale,10)
        return top+.13*scale

    def horizontal_drum(x,z,y,length,r):
        def ring(xx,radius):
            return [(xx,y+radius*cos(tau*j/14),z+radius*sin(tau*j/14)) for j in range(14)]
        rings = [ring(x+u*length,rad*r) for u,rad in ((-.50,.81),(-.455,1),(.455,1),(.50,.81))]
        for a,b in zip(rings,rings[1:]):
            for j in range(14):
                m.quad(petrol,a[j-1],a[j],b[j],b[j-1])
        for j in range(1,13):
            m.tri(edge,rings[0][0],rings[0][j+1],rings[0][j])
            m.tri(edge,rings[-1][0],rings[-1][j],rings[-1][j+1])

    def oil_unit(x,z):
        m.prism(stone,footprint(x,z,2.69,2.30,.18),.13,.37)
        for dx in (-.73,.73):
            m.box(iron,(x+dx,.51,z),(.23,.27,1.74))
        for mat,w,d,low,high in ((iron,2.16,1.84,.59,.77),(petrol,2.02,1.62,.75,2.17),
                                 (iron,2.17,1.79,2.17,2.27),(edge,2.21,1.83,2.27,2.34),
                                 (petrol,2.03,1.66,2.34,2.42)):
            m.prism(mat,footprint(x,z,w,d,.19),low,high)
        for side in (-1,1):
            for j in range(7):
                m.box(petrol,(x-.72+j*.24,1.48,z+.88*side),(.067,1.07,.28))
            for j in range(5):
                m.box(petrol,(x+1.095*side,1.49,z-.48+j*.24),(.25,1.02,.065))
            for yy in (.96,1.99):
                m.box(iron,(x,yy,z+.92*side),(1.52,.083,.124))
            m.box(edge,(x+side*.55,2.53,z+.45),(.12,.25,.13))
        horizontal_drum(x,z+.45,2.76,1.78,.27)
        for j,dx in enumerate((-.625,0,.625)):
            y = bushing(x+dx,z-.30,2.42,1.00 if j==1 else .79,4,chalk)
            if j==1:
                m.beam(copper,(x,y,z-.30),(x+.16,y+.14,z-.12),.065)
                m.beam(copper,(x+.16,y+.14,z-.12),(x+.37,3.02,z+.38),.065)
        m.box(brass,(x,1.63,z-1.037),(.37,.23,.041))
    oil_unit(9.11,-4.62)
    oil_unit(11.62,-1.34)

    # Three silhouettes above the switch house mark the terminal rack from the rear.
    for x in (sx-1.11,sx+1.11):
        m.box(stone,(x,5.63,6.77),(.47,.31,.52))
        m.box(petrol,(x,6.02,6.77),(.19,.68,.22))
    m.box(petrol,(sx,6.39,6.77),(2.64,.18,.27))
    for dx in (-.96,0,.96):
        y=bushing(sx+dx,6.77,6.48,1.08,5,oxblood)
        m.beam(copper,(sx+dx,y,6.77),(sx+dx,7.56,6.04),.073)
        m.beam(copper,(sx+dx,7.56,6.04),(sx+dx,7.64,5.46),.073)
        bushing(sx+dx,5.46,5.54,.93,3,chalk)
        m.beam(copper,(sx+dx,7.64,5.46),(sx+dx,6.34,5.46),.066)

    # Brick gateposts and openwork leave a view across both machines to the bridge.
    m.prism(slab,[(1.54,-6.99),(13.63,-6.99),(13.63,8.92),(1.54,8.92)],0,.115)
    m.prism(stone,[(2.23,-7.12),(7.64,-7.12),(7.64,8.96),(2.23,8.96)],.110,.139)
    m.prism(clinker,footprint(10.43,-3.04,6.06,7.07,.25),.11,.137)
    for z in (-5.85,-1.52,3.45,7.31):
        m.box(tar,(5.02,.141,z),(4.94,.008,.032))
    for z in (-5.77,7.35):
        m.box(iron,(7.38,.15,z),(.31,.02,.84))
        for j in range(5):
            m.box(edge,(7.38,.166,z-.30+.15*j),(.28,.019,.036))

    def post(x,z):
        m.prism(stone,footprint(x,z,.76,.76,.075),.11,.37)
        m.prism(brick,footprint(x,z,.61,.61,.04),.37,2.29)
        m.box(glaze,(x,2.27,z),(.69,.17,.69))
        m.prism(biscuit,footprint(x,z,.77,.77,.08),2.36,2.51)
        m.prism(gold,footprint(x,z,.57,.57,.085),2.51,2.57)

    def iron_panel(face, gate=False, flip=False):
        length = face.length
        if gate:
            face.block(iron,0,length,.35,.55,-.054,.054)
        else:
            face.block(clinker,0,length,.13,.43,-.15,.15)
            face.block(stone,0,length,.43,.52,-.18,.18)
        for y in (.63,1.47,1.97):
            face.block(bronze,0,length,y-.045,y+.045,-.055,.055)
        count = max(3,round(length/.28))
        for j in range(count+1):
            u=length*j/count
            t=(1-j/count) if flip else j/count
            top = 2.12+(.13*t if gate else 0)
            face.block(bronze,u-.025,u+.025,.48,top,-.04,.041)
            if gate and j%2==0:
                face.block(edge,u-.037,u+.037,top-.056,top+.022,-.052,.052)
        if gate:
            for frac in (.46,.74,.96):
                a,b=(length, length*(1-frac)) if flip else (0,length*frac)
                face.line(edge,(a,.60,.082),(b,1.92,.082),.055,.045)

    for x,z in ((1.97,-6.76),(7.66,-6.76),(13.39,-6.76),(13.39,-2.62),(13.39,1.15)):
        post(x,z)
    mid = 4.82
    iron_panel(Elevation(m,(2.30,-6.76),(mid-.035,-6.76)),True)
    iron_panel(Elevation(m,(mid+.035,-6.76),(7.33,-6.76)),True,True)
    m.box(brass,(mid,1.38,-6.85),(.25,.12,.074))
    iron_panel(Elevation(m,(7.98,-6.76),(13.07,-6.76)))
    for a,b in ((-6.43,-2.94),(-2.30,.83)):
        iron_panel(Elevation(m,(13.39,a),(13.39,b)))
    for x in (2.17,8.69):
        m.cyl(iron,(x,.59,1.48),.116,.89,12)
        m.cyl(gold,(x,.89,1.48),.12,.13,12)
        m.cyl(edge,(x,1.07,1.48),.128,.09,12,.08)
    # An awning and a low loading stoop finish the return to the rear service door.
    u=back_holes[0][0]
    back.block(stone,u-1.77,u+1.77,.02,.26,-.09,.80)
    back.block(roof,u-1.95,u+1.95,3.74,3.91,-.07,1.12)
    for du in (-1.52,1.52):
        back.line(bronze,(u+du,4.47,.10),(u+du,3.87,1.02),.063)
