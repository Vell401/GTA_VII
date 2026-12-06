"""Cypress No. 8, a brick engine house and tiled hose tower in Luma Bay."""

from math import asin, atan2, cos, degrees, hypot, pi, sin


TITLE = "Пожарное депо Cypress No. 8"
CATEGORY = "Общественное здание"


def build(m):
    brick = m.mat("Cypress running-bond brick", "#a45643", .88, finish="brick")
    clinker = m.mat("Dark ironspot brick", "#753e34", .91, finish="brick")
    sand = m.mat("Buff cast limestone", "#d9b88c", .78, finish="concrete")
    pale = m.mat("Light arch voussoirs", "#e7cda5", .79, finish="concrete")
    joint = m.mat("Recessed stone joints", "#987c61", .91)
    render = m.mat("Crew quarters limewash", "#debc8d", .9, finish="plaster")
    floor = m.mat("Trowelled garage floor", "#958b78", .81, finish="concrete")
    roof = m.mat("Mineral roof felt", "#606460", .93, finish="concrete")
    clay = m.mat("Mission pan tiles", "#a9583e", .87)
    terra = m.mat("Fired tile covers", "#c1724b", .82)
    umber = m.mat("Weathered tile covers", "#ad6143", .87)
    green = m.mat("Deep cypress enamel", "#294e48", .5, metal=.16)
    copper = m.mat("Oxidised copper flashing", "#53796d", .53, metal=.48)
    iron = m.mat("Oiled steelwork", "#35423f", .47, metal=.55)
    red = m.mat("Engine-red sectional doors", "#a13d33", .46, metal=.25)
    dark_red = m.mat("Pressed oxblood panels", "#78372f", .61, metal=.18)
    bronze = m.mat("Patinated brass", "#ae8650", .4, metal=.68)
    timber = m.mat("Oiled fir", "#8d6043", .78, finish="wood")
    shade = m.mat("Recess shadow", "#2e3b39", .83)
    sash = m.mat("Mineral blue window glass", "#658784", .21, metal=.25)
    clear = m.mat("Engine door clear glass", "#90ada1", .19, alpha=.19)
    light = m.mat("Warm opal lens", "#f7d8a1", .34, emission=.26)
    locker = m.mat("Workshop sage", "#789183", .65, metal=.16)
    lining = m.mat("Apparatus hall lining", "#cfbfa3", .89, finish="plaster")
    ochre = m.mat("Canvas turnout coat", "#d39a45", .87)
    stripe = m.mat("Warm ivory enamel", "#e5cca0", .61)

    def block(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    class Face:
        """A street or service elevation, measured along the wall and out from it."""
        def __init__(self, x, z, tx, tz):
            self.x, self.z, self.tx, self.tz = x, z, tx, tz
            self.yaw = -degrees(atan2(tz, tx))

        def p(self, s, y, d=0):
            return self.x+s*self.tx+d*self.tz, y, self.z+s*self.tz-d*self.tx

        def box(self, mat, s, y, d, w, h, depth):
            m.box(mat, self.p(s, y, d), (w, h, depth), self.yaw)

        def wall(self, mat, a, b, low, high, out=0, thick=.37):
            self.box(mat, (a+b)/2, (low+high)/2, out-thick/2, b-a, high-low, thick)

        def pane(self, mat, a, b, low, high, d):
            m.quad(mat, self.p(a, low, d), self.p(a, high, d),
                   self.p(b, high, d), self.p(b, low, d))

        def rod(self, mat, a, b, w, h=None):
            m.beam(mat, self.p(*a), self.p(*b), w, h)

        def relief(self, mat, points, out, back):
            # Convex sections used for cut stone, shields and folded bracket plates.
            area = sum(a[0]*b[1]-b[0]*a[1] for a, b in zip(points, points[1:]+points[:1]))
            points = points if area < 0 else list(reversed(points))
            outer = [self.p(s, y, out) for s, y in points]
            inner = [self.p(s, y, back) for s, y in points]
            for i in range(1, len(points)-1):
                m.tri(mat, outer[0], outer[i], outer[i+1])
                m.tri(mat, inner[0], inner[i+1], inner[i])
            for i in range(len(points)):
                m.quad(mat, outer[i], outer[i-1], inner[i-1], inner[i])

    def openings(face, length, low, high, holes, material, thickness=.39):
        start = 0
        for s, width, sill, head in holes:
            a, b = s-width/2, s+width/2
            face.wall(material, start, a, low, high, thick=thickness)
            if sill > low:
                face.wall(material, a, b, low, sill, thick=thickness)
            if head < high:
                face.wall(material, a, b, head, high, thick=thickness)
            start = b
        face.wall(material, start, length, low, high, thick=thickness)

    def casement(face, s, w, bottom, head, columns=3):
        a, b = s-w/2, s+w/2
        face.wall(shade, a, b, bottom, head, -.27, .075)
        face.pane(sash, a+.035, b-.035, bottom+.035, head-.035, -.235)
        for i in range(columns+1):
            x = a+.045+i*(w-.09)/columns
            face.box(green, x, (bottom+head)/2, -.16, .075, head-bottom, .135)
        for y in (bottom+.047, head-.048, head-.44):
            face.box(green, s, y, -.158, w, .084, .14)
        face.box(sand, s, bottom-.07, -.005, w+.23, .14, .37)
        face.box(sand, s, head+.085, -.05, w+.27, .17, .33)

    def door(face, s, w, bottom, head):
        a, b = s-w/2, s+w/2
        face.wall(shade, a, b, bottom, head, -.32, .06)
        face.wall(green, a+.06, b-.06, bottom+.025, head-.06, -.263, .075)
        face.wall(timber, a+.14, b-.14, bottom+.075, head-.49, -.213, .07)
        face.wall(sash, a+.27, b-.27, bottom+1.01, head-.67, -.17, .045)
        for x in (a+.28, s, b-.28):
            face.box(green, x, (bottom+1.01+head-.67)/2, -.14, .04, head-bottom-1.68, .052)
        face.wall(green, a+.23, b-.23, bottom+.22, bottom+.79, -.163, .045)
        face.wall(sash, a+.12, b-.12, head-.43, head-.11, -.202, .05)
        face.box(bronze, b-.23, 1.10, -.102, .065, .27, .11)
        face.box(sand, s, bottom+.014, -.045, w+.08, .045, .72)

    def lantern(face, s, y):
        face.box(iron, s, y+.10, .055, .15, .41, .11)
        face.box(iron, s, y+.22, .17, .095, .07, .32)
        face.box(light, s, y, .29, .20, .30, .19)
        for h in (y-.19, y+.175):
            face.box(green, s, h, .29, .29, .072, .27)
        for dx in (-.104, .104):
            face.box(iron, s+dx, y, .384, .027, .32, .032)

    # Pantile covers run up each roof pitch and stop at its hip. Their curved
    # ends, the hips themselves and the ridge remain rounded in close views.
    def tile_roll(a, b, r, mat):
        dx, dz = b[0]-a[0], b[2]-a[2]
        length = hypot(dx, dz)
        ux, uz = dz/length, -dx/length
        def cross_section(p):
            return [(p[0]+r*cos(i*pi/4)*ux, p[1]+r*.78*sin(i*pi/4),
                     p[2]+r*cos(i*pi/4)*uz) for i in range(5)]
        lower, upper = cross_section(a), cross_section(b)
        for i in range(4):
            m.quad(mat, lower[i], lower[i+1], upper[i+1], upper[i])
            m.tri(mat, a, lower[i+1], lower[i])
            m.tri(mat, b, upper[i], upper[i+1])

    def tile_hip(x0, x1, z0, z1, eave, rise):
        cx, width, length = (x0+x1)/2, x1-x0, z1-z0
        hip = min(width*.48, length*.47)
        a, b = (x0,eave,z0), (x1,eave,z0)
        c, d = (x1,eave,z1), (x0,eave,z1)
        g, h = (cx,eave+rise,z0+hip), (cx,eave+rise,z1-hip)
        block(timber, x0, x1, eave-.15, eave, z0, z1)
        m.tri(clay, a, g, b)
        m.quad(clay, b, g, h, c)
        m.tri(clay, c, h, d)
        m.quad(clay, d, h, g, a)
        for side in (-1, 1):
            count = round(width/.36)
            for j in range(count):
                x = x0+(j+.5)*width/count
                t = 1-abs(x-cx)/(width/2)
                z = z0 if side < 0 else z1
                tile_roll((x,eave+.008,z), (x,eave+t*rise+.008,z-side*t*hip),
                          .061, umber if j % 4 == 1 else terra)
            count = round(length/.36)
            for j in range(count):
                z = z0+(j+.5)*length/count
                t = min(1, (z-z0)/hip, (z1-z)/hip)
                x = x0 if side < 0 else x1
                tile_roll((x,eave+.008,z), (x-side*t*width/2,eave+t*rise+.008,z),
                          .061, umber if j % 5 == 2 else terra)
        for p, q in ((a,g),(b,g),(c,h),(d,h),(g,h)):
            tile_roll((p[0],p[1]+.045,p[2]), (q[0],q[1]+.045,q[2]), .12, terra)

    # The apparatus floor continues through both deep stone portals to the sloping apron.
    x0, x1, z0, z1 = -11.2, 3.0, -8.0, 8.0
    front, east = Face(x0,z0,1,0), Face(x1,z0,0,1)
    rear, west = Face(x1,z1,-1,0), Face(x0,z1,0,-1)
    block(floor, x0, x1, 0, .145, -7.30, z1+.06)
    near, far = -9.16, -7.30
    m.quad(floor,(x0-.12,.014,near),(x0-.12,.145,far),
           (x1+.12,.145,far),(x1+.12,.014,near))
    for x in (x0-.12, x1+.12):
        points = [(x,0,near),(x,.014,near),(x,.145,far),(x,0,far)]
        m.quad(floor, *(points if x > 0 else reversed(points)))

    centres, half, spring, rise = (3.72,10.43), 2.47, 4.23, .70
    radius = (half*half+rise*rise)/(2*rise)
    ang = asin(half/radius)
    plate = 6.27
    ends = ((0,centres[0]-half), (centres[0]+half,centres[1]-half),
            (centres[1]+half,x1-x0))
    for a,b in ends:
        front.wall(brick,a,b,.02,plate,thick=.88)
        front.wall(clinker,a,b,.02,.71,.035,.92)
        front.wall(sand,a,b,.69,.79,.087,.90)

    for s in centres:
        def arc(angle, r=radius):
            return s+r*sin(angle), spring+rise-radius+r*cos(angle)
        samples = [arc(-ang+2*ang*i/15) for i in range(16)]
        header = [(x0+u,v) for u,v in samples] + [(x0+s+half,plate),(x0+s-half,plate)]
        m.profile(brick, header, z0, z0+.88)
        for j in range(15):
            a, b = -ang+2*ang*j/15, -ang+2*ang*(j+1)/15
            front.relief(joint,[arc(a,radius-.023),arc(a,radius+.37),
                                arc(b,radius+.37),arc(b,radius-.023)],.083,-.896)
            a, b = a+.0025, b-.0025
            r0, r1 = (radius-.08,radius+.50) if j==7 else (radius-.04,radius+.36)
            front.relief(pale if j%4==3 else sand,[arc(a,r0),arc(a,r1),arc(b,r1),arc(b,r0)],
                         .205 if j==7 else .147,-.06)
        for side in (-1,1):
            jamb = s+side*(half+.13)
            front.box(joint,jamb,(spring+.15)/2,-.375,.29,spring-.15,1.01)
            for j in range(7):
                low=.14+(spring-.14)*j/7
                high=.14+(spring-.14)*(j+1)/7
                front.wall(sand,jamb-.146,jamb+.146,low+.012,high-.012,.15,.78)
            front.box(pale,jamb,spring+.025,-.22,.55,.18,.91)
            front.box(sand,jamb,.28,-.20,.46,.39,.86)
            front.box(iron,s+side*(half-.04),(spring+.15)/2,-.89,.16,spring-.15,.37)
        a, b, offset = s-half+.08, s+half-.08, -.99
        front.pane(clear,a,b,1.02,spring-.05,offset)
        front.wall(red,a,b,.145,1.06,offset+.055,.125)
        for j in range(4):
            mi=a+(j+.5)*(b-a)/4
            front.box(dark_red,mi,.66,offset+.071,(b-a)/4-.15,.55,.045)
            front.box(red,mi,.68,offset+.102,(b-a)/4-.25,.41,.035)
        for j in range(5):
            u=a+.046+j*(b-a-.092)/4
            front.box(red,u,(spring+.16)/2,offset+.005,.095,spring-.16,.16)
        for y in (.22,1.04,2.08,3.11,spring-.025):
            front.box(red,s,y,offset+.016,b-a,.116,.16)
        front.box(iron,s,.19,offset+.078,b-a,.063,.078)
        front.box(bronze,s+.42,1.075,offset+.125,.32,.045,.095)
        for p,q in zip(samples,samples[1:]):
            m.tri(sash,front.p(s,spring,offset),front.p(*p,offset),front.p(*q,offset))
        for j in (3,6,9,12):
            u,v=samples[j]
            front.rod(green,(s+(u-s)*.60,spring,offset+.045),(u,v,offset+.045),.065,.07)
        for u in (s-half+.23,s+half-.23):
            front.box(stripe,u,.15,-6.30,.084,.013,10.1)
        front.box(iron,s,.112,.34,2*half-.03,.025,.18)
        for j in range(18):
            front.box(floor,s-half+.13+j*(2*half-.26)/17,.127,.34,.075,.016,.155)

    # Raised Mission parapet. The coping follows the two concave shoulders.
    crest = [(0,6.69),(.46,6.69),(.46,6.91),(1.38,6.91),(1.58,6.67),
             (3.52,6.67),(4.13,6.72),(4.77,6.92),(5.15,7.20),(5.36,7.53),
             (5.88,7.53),(6.34,7.91),(7.86,7.91),(8.32,7.53),(8.84,7.53),
             (9.05,7.20),(9.43,6.92),(10.07,6.72),(10.68,6.67),(12.62,6.67),
             (12.82,6.91),(13.74,6.91),(13.74,6.69),(14.20,6.69)]
    m.profile(brick,[(x0,6.24),(x1,6.24)]+[(x0+s,h) for s,h in reversed(crest)],z0,z0+.52)
    for (a,y),(b,v) in zip(crest,crest[1:]):
        if a != b:
            front.relief(pale,[(a,y-.025),(a,y+.12),(b,v+.12),(b,v-.025)],.115,-.59)
    front.wall(clinker,.09,14.11,5.69,5.89,.058,.44)
    front.box(sand,7.10,6.17,.102,7.70,.69,.25)
    front.box(green,7.10,6.17,.243,7.36,.51,.08)
    m.sign("CYPRESS FIRE DEPT.",front.p(7.10,6.17,.303),6.89,.40,color="#ffe6b7")
    for s in (3.13,11.07):
        front.box(bronze,s,6.17,.115,.15,.22,.11)
    # A cypress in relief above the civic nameplate.
    def badge(face,s,y,d,scale,mat):
        pts=[(s+scale*u,y+scale*v) for u,v in ((-.50,.48),(.50,.48),(.47,-.15),
             (.27,-.41),(0,-.56),(-.27,-.41),(-.47,-.15))]
        face.relief(mat,pts,d,d-.08)
    badge(front,7.10,7.14,.095,1.04,sand)
    badge(front,7.10,7.14,.143,.88,green)
    for y, h, w in ((7.00,.41,.23),(7.17,.37,.18),(7.34,.27,.11)):
        front.relief(pale,[(7.10-w,y-.05),(7.10,y+h),(7.10+w,y-.05)],.172,.145)
    front.box(bronze,7.10,6.99,.16,.072,.28,.036)
    lantern(front,7.10,3.28)

    west_windows=[(s,2.28,2.92,5.18) for s in (2.22,6.15,10.09,14.00)]
    openings(west,16,.07,6.28,west_windows,brick)
    for hole in west_windows:
        casement(west,*hole)
    for s in (.33,4.21,8.13,12.05,15.65):
        west.box(clinker,s,3.13,.032,.43,6.10,.20)
        west.box(sand,s,5.91,.083,.50,.16,.20)
    east_windows=[(s,1.84,4.20,5.57) for s in (2.66,8.10,13.50)]
    openings(east,16,.07,6.28,east_windows,brick)
    for hole in east_windows:
        casement(east,*hole)
    back_holes=[(3.55,4.35,.145,4.35),(10.23,3.97,2.76,4.89)]
    openings(rear,14.2,.145,6.28,back_holes,brick)
    s,w,lo,hi=back_holes[0]
    rear.wall(green,s-w/2,s+w/2,lo,hi,-.25,.12)
    for j in range(13):
        rear.box(copper,s,.28+j*.315,-.166,w-.10,.043,.095)
    for dx in (-1.43,-.48,.48,1.43):
        rear.box(iron,s+dx,3.30,-.113,.78,.39,.06)
        rear.box(sash,s+dx,3.30,-.072,.66,.29,.035)
    rear.box(iron,s,4.49,.24,w+.61,.17,1.09)
    for dx in (-1.75,1.75):
        rear.rod(iron,(s+dx,4.51,.74),(s+dx,5.03,.04),.055)
    rear.box(floor,s,.068,.37,w+.50,.134,1.60)
    casement(rear,*back_holes[1],columns=5)
    for f,length in ((west,16),(east,16),(rear,14.2)):
        f.wall(brick,0,length,6.25,6.58,.018,.32)
        f.wall(sand,-.045,length+.045,6.56,6.67,.086,.43)
    for s in (6.49,13.64):
        rear.box(iron,s,1.29,.061,.14,2.27,.15)
        rear.box(copper,s,1.66,.155,.38,.48,.14)
        rear.box(sand,s,1.70,.237,.18,.14,.037)

    # Lockers, coat hooks and the boot bench face the engine doors.
    block(lining,-10.78,-4.04,.15,2.70,7.50,7.67)
    rack=Face(-10.70,7.41,1,0)
    rack.wall(locker,.13,5.75,.20,.30,.71,.80)
    for j in range(7):
        s=.22+j*.793
        rack.wall(shade,s,s+.77,.30,2.29,.04,.14)
        for k in (s,s+.744):
            rack.box(locker,k,1.29,.36,.044,2.02,.68)
        for y in (.44,1.91,2.28):
            rack.box(locker,s+.373,y,.36,.74,.052,.68)
        if j in (0,3,6):
            rack.wall(locker,s+.028,s+.717,.46,2.23,.70,.053)
            for y in (1.91,1.99,2.07):
                rack.box(green,s+.37,y,.736,.47,.026,.024)
            rack.box(iron,s+.61,1.32,.759,.044,.23,.074)
        else:
            rack.rod(bronze,(s+.38,1.81,.16),(s+.38,1.71,.29),.045)
            rack.rod(bronze,(s+.38,1.71,.29),(s+.38,1.77,.35),.045)
            for side in (-1,1):
                rack.rod(timber,(s+.38,1.70,.30),(s+.38+side*.24,1.57,.30),.046)
            if j in (2,4,5):
                rack.wall(ochre,s+.16,s+.60,.85,1.63,.37,.19)
                rack.wall(stripe,s+.16,s+.60,.96,1.03,.382,.04)
                for side in (-1,1):
                    rack.rod(ochre,(s+.38+side*.17,1.57,.30),
                             (s+.38+side*.29,1.12,.34),.13,.13)
    rack.box(timber,3.0,.48,1.20,5.16,.11,.44)
    for s in (.75,3.00,5.25):
        rack.box(iron,s,.31,1.20,.095,.34,.38)
    # Nearer wall racks and rolled canvas hose are visible through the opposite glazing.
    for z in (-2.70,.85,4.40):
        block(lining,2.50,2.65,.16,3.26,z-1.36,z+1.36)
        block(timber,2.42,2.52,1.64,1.81,z-1.22,z+1.22)
        for j in range(4):
            zz=z-.87+j*.58
            m.beam(bronze,(2.43,1.73,zz),(2.29,1.62,zz),.046)
            m.beam(bronze,(2.29,1.62,zz),(2.25,1.70,zz),.046)
    hose=Face(x0+.39,-4.15,0,1)
    hose.wall(lining,0,3.47,.15,2.73,.065,.17)
    hose.wall(green,0,3.47,.15,.86,.084,.16)
    hose.box(timber,1.73,.88,.36,3.49,.12,.75)
    for s in (.92,2.50):
        for r,d,mat in ((.53,.39,iron),(.475,.43,ochre),(.34,.45,timber),
                        (.28,.47,ochre),(.13,.50,iron)):
            disc=[(s+r*cos(j*pi/10),1.53+r*sin(j*pi/10)) for j in range(20)]
            hose.relief(mat,disc,d,d-.075)
        hose.rod(ochre,(s+.43,1.42,.37),(s+.47,.99,.47),.096,.074)
    # Longitudinal roof monitor admits daylight above the painted steel crossbeams.
    mx0,mx1,mz0,mz1=-6.12,-2.14,-4.29,5.77
    for a,b,c,d in ((x0,mx0,z0+.36,z1-.27),(mx1,x1,z0+.36,z1-.27),
                    (mx0,mx1,z0+.36,mz0),(mx0,mx1,mz1,z1-.27)):
        block(roof,a,b,6.05,6.28,c,d)
    for z in (-4.65,.44,5.95):
        block(iron,x0+.37,x1-.37,5.63,5.88,z-.075,z+.075)
        for x,direction in ((x0+.38,1),(x1-.38,-1)):
            m.beam(iron,(x,5.00,z),(x+direction*1.12,5.70,z),.095)
    for z in (mz0,mz1):
        block(green,mx0-.06,mx1+.06,6.24,6.48,z-.06,z+.06)
    for xx in (mx0,mx1):
        block(green,xx-.067,xx+.067,6.24,6.48,mz0+.06,mz1-.06)
        block(green,xx-.08,xx+.08,7.23,7.31,mz0,mz1)
        near_sash=Face(xx,mz0,0,1)
        near_sash.pane(clear,0,mz1-mz0,6.48,7.23,0)
        for j in range(8):
            z=mz0+j*(mz1-mz0)/7
            block(copper,xx-.091,xx+.091,6.44,7.35,z-.042,z+.042)
    mid=(mx0+mx1)/2
    for z in (mz0,mz1):
        m.profile(green,[(mx0,6.43),(mx1,6.43),(mx1,7.28),(mid,7.98),(mx0,7.28)],z-.07,z+.07)
    gable=[(mx0-.21,7.23),(mid,7.99),(mx1+.21,7.23),(mx1+.21,7.35),(mid,8.13),(mx0-.21,7.35)]
    m.profile(copper,gable,mz0-.18,mz1+.18)
    for j in range(6):
        z=mz0-.08+j*(mz1-mz0+.16)/5
        for xx in (mx0-.18,mx1+.18):
            m.beam(green,(xx,7.36,z),(mid,8.15,z),.064,.052)

    # The watch office has its own public porch and a row of smaller mess-room windows.
    wx0,wx1,wz0,wz1=3.0,10.60,-6.88,6.30
    wf,wr,wb=Face(wx0,wz0,1,0),Face(wx1,wz0,0,1),Face(wx1,wz1,-1,0)
    block(floor,wx0,wx1,0,.17,wz0,wz1)
    wing_holes=[(2.07,2.77,.92,2.80),(5.60,1.68,.17,2.81)]
    openings(wf,7.60,.17,3.95,wing_holes,render,.50)
    casement(wf,*wing_holes[0])
    door(wf,*wing_holes[1])
    wf.box(sand,5.60,.083,.38,2.63,.16,1.24)
    for s in (4.39,6.81):
        wf.box(sand,s,1.51,-.015,.25,2.68,.45)
        wf.box(pale,s,2.81,.037,.39,.17,.48)
        wf.box(timber,s,2.99,.31,.16,.18,.93)
        wf.rod(timber,(s,2.61,.12),(s,3.01,.67),.11)
    wf.box(timber,5.60,3.065,.35,2.94,.16,1.10)
    wf.box(copper,5.60,3.165,.35,3.08,.089,1.16)
    for s in (.48,4.04,7.20):
        wf.box(clinker,s,.44,.015,.43,.72,.44)
    lantern(wf,6.92,2.03)
    wf.box(green,3.90,1.78,.083,.83,.39,.095)
    m.sign("OFFICE",wf.p(3.90,1.78,.143),.72,.20,color="#ffe2a8")
    right_holes=[(1.70,1.88,1.00,2.69),(4.34,1.88,1.00,2.69),(7.15,1.41,.17,2.61)]
    openings(wr,wz1-wz0,.17,3.95,right_holes,render,.41)
    for hole in right_holes[:2]:
        casement(wr,*hole,columns=2)
    door(wr,*right_holes[-1])
    wr.box(iron,7.15,2.78,.26,1.91,.10,.95)
    for s in (6.43,7.87):
        wr.rod(iron,(s,2.82,.64),(s,3.16,.06),.041)
    wr.box(floor,7.15,.095,.21,1.83,.17,.87)
    openings(wb,7.60,.17,3.95,[(5.92,1.53,1.23,2.61)],render)
    casement(wb,5.92,1.53,1.23,2.61,columns=2)
    for f,length,breaks in ((wf,7.60,[(0,4.74),(6.46,7.60)]),
                            (wr,wz1-wz0,[(0,6.43),(7.87,wz1-wz0)]),
                            (wb,7.60,[(0,7.60)])):
        for a,b in breaks:
            f.wall(clinker,a,b,.14,.51,.031,.41)
            f.wall(sand,a,b,.50,.575,.062,.39)
        f.wall(timber,0,length,3.68,3.83,.045,.33)
    tile_hip(wx0-.23,wx1+.39,wz0-.39,wz1+.34,4.045,1.43)

    # Hose tower. The upper chamber is open between four corner piers, with a
    # pair of pitched metal louvres on each elevation below the overhanging cap.
    tx,tz,tw=8.77,5.97,3.68
    xl,xr,zf,zb=tx-tw/2,tx+tw/2,tz-tw/2,tz+tw/2
    tower=(Face(xl,zf,1,0),Face(xr,zf,0,1),Face(xr,zb,-1,0),Face(xl,zb,0,-1))
    for f in tower:
        holes=[(tw/2,.67,6.82,8.66)]
        openings(f,tw,.08,13.55,holes,brick,.32)
        f.wall(shade,1.505,2.175,6.82,8.66,-.247,.065)
        f.wall(sash,1.60,2.08,6.92,8.55,-.202,.053)
        for y in (7.48,8.09):
            f.box(iron,tw/2,y,-.149,.49,.056,.087)
        f.box(sand,tw/2,6.78,-.016,.87,.13,.36)
        f.box(sand,tw/2,8.71,-.025,.85,.13,.32)
        for s in (.175,tw-.175):
            f.box(clinker,s,8.98,.036,.24,8.91,.14)
        f.wall(sand,-.08,tw+.08,13.28,13.48,.10,.48)
        f.wall(clinker,-.05,tw+.05,13.47,13.70,.065,.42)
        for a,b in ((0,.45),(tw/2-.155,tw/2+.155),(tw-.45,tw)):
            f.wall(brick,a,b,13.69,16.42,.022,.39)
        for a,b in ((.45,tw/2-.155),(tw/2+.155,tw-.45)):
            f.wall(shade,a,b,13.71,16.30,-.29,.075)
            for j in range(7):
                y=13.92+j*.325
                m.quad(copper,f.p(a+.02,y-.065,.062),f.p(b-.02,y-.065,.062),
                       f.p(b-.02,y+.12,-.17),f.p(a+.02,y+.12,-.17))
                f.box(green,(a+b)/2,y-.087,.047,b-a-.035,.066,.081)
            f.box(pale,(a+b)/2,16.41,.075,b-a+.10,.16,.48)
        for s in (.32,1.09,1.84,2.59,3.36):
            f.box(sand,s,16.66,.106,.23,.34,.36)
    for mat,bottom,top,extra in ((clinker,16.39,16.65,.035),(sand,16.74,16.91,.17),
                                  (green,16.91,16.99,.23)):
        block(mat,xl-extra,xr+extra,bottom,top,zf-extra,zb+extra)
    tile_hip(xl-.35,xr+.35,zf-.35,zb+.35,17.14,1.18)
    m.cyl(copper,(tx,18.48,tz),.12,.32,12,top_radius=.065)
    m.cyl(bronze,(tx,18.66,tz),.09,.16,12,top_radius=.023)

    # Cast relief numerals keep the station's identity legible across the street.
    for f in tower[:2]:
        s,y=tw/2,11.13
        badge(f,s,y,.102,1.97,sand)
        badge(f,s,y,.168,1.73,green)
        for v,rx,ry in ((.23,.36,.32),(-.30,.41,.37)):
            for j in range(14):
                a,b=j*2*pi/14,(j+1)*2*pi/14
                def digit(angle, inset):
                    return s+(rx-inset)*cos(angle), y+v+(ry-inset)*sin(angle)
                out=.205 if v>0 else .197
                f.relief(pale,[digit(a,0),digit(b,0),digit(b,.118),digit(a,.118)],out,.164)
