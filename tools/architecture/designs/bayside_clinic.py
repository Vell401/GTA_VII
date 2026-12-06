"""Bayside Clinic, a sea-glass waiting pavilion and an ironspot-brick consulting wing."""

from math import atan2, cos, degrees, hypot, pi, sin, sqrt


TITLE = "Клиника Bayside"
CATEGORY = "Общественное здание"


def build(m):
    brick = m.mat("Buff ironspot brick", "#d9bc9a", .82, finish="brick")
    clinker = m.mat("Honey fired brick", "#ba8864", .78, finish="brick")
    porcelain = m.mat("Oyster glazed ceramic", "#ede0c5", .45)
    render = m.mat("Chalk limewash", "#e7d9bb", .85, finish="plaster")
    stone = m.mat("Cast shell aggregate", "#c5b7a3", .84, finish="concrete")
    terrazzo = m.mat("Pale lobby terrazzo", "#dccfba", .68, finish="concrete")
    drive = m.mat("Brushed forecourt concrete", "#a9a69a", .87, finish="concrete")
    timber = m.mat("Douglas fir laminations", "#b27a4d", .62, finish="wood")
    maple = m.mat("Honey maple joinery", "#cba578", .61, finish="wood")
    petrol = m.mat("Deep inlet enamel", "#28585b", .43, .22)
    steel = m.mat("Graphite bronze frames", "#354646", .47, .47)
    zinc = m.mat("Sea-grass zinc", "#7d9e93", .46, .38)
    seam = m.mat("Standing seam hems", "#9eb6a6", .39, .44)
    sage = m.mat("Celadon sun shutters", "#a6bcaa", .53, .16)
    dark_roof = m.mat("Warm grey roof membrane", "#888b7e", .87)
    clear = m.mat("Clear waiting room glass", "#b5d7d0", .14, .06, alpha=.19)
    high_glass = m.mat("High sea-glass transoms", "#95bfba", .22, .12, alpha=.41)
    frost = m.mat("Acid-etched consult glass", "#acc6bf", .31, .12)
    blue_glass = m.mat("Recessed privacy glass", "#567b80", .21, .22)
    linen = m.mat("Eucalyptus upholstery", "#739c8b", .91)
    teal = m.mat("Deep water mosaic", "#477c77", .47)
    terracotta = m.mat("Persimmon enamel", "#ae5b43", .55, .12)
    amber = m.mat("Golden tactile stone", "#cba059", .80)
    opal = m.mat("Opal marker lenses", "#eff0d4", .29, emission=.27)
    filament = m.mat("Soft pendant diffuser", "#ffe4b2", .35, emission=.46)
    level = .15

    def box(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    class Face:
        """U follows the elevation, and V is measured inward from its outer face."""
        def __init__(self, a, b):
            self.x, self.z = a
            dx, dz = b[0]-self.x, b[1]-self.z
            self.w = hypot(dx, dz)
            self.tx, self.tz = dx/self.w, dz/self.w
            self.yaw = degrees(atan2(-dz, dx))

        def p(self, u, y, v=0):
            return self.x+u*self.tx-v*self.tz, y, self.z+u*self.tz+v*self.tx

        def block(self, mat, a, b, low, high, outer, inner):
            m.box(mat, self.p((a+b)/2, (low+high)/2, (outer+inner)/2),
                  (b-a, high-low, inner-outer), self.yaw)

        def pane(self, mat, a, b, low, high, v):
            m.quad(mat, self.p(a,low,v), self.p(a,high,v),
                   self.p(b,high,v), self.p(b,low,v))

        def sign(self, text, u, y, v, w, h):
            m.sign(text, self.p(u,y,v), w, h, self.yaw)

    def rim(outer, inner, lo, hi, outside, topmat):
        for i, a in enumerate(outer):
            b, c, d = outer[(i+1) % len(outer)], inner[(i+1) % len(inner)], inner[i]
            def at(p, y):
                return p[0], y, p[1]
            m.quad(outside, at(a,lo), at(a,hi), at(b,hi), at(b,lo))
            m.quad(outside, at(c,lo), at(c,hi), at(d,hi), at(d,lo))
            m.quad(topmat, at(a,hi), at(d,hi), at(c,hi), at(b,hi))
            m.quad(outside, at(a,lo), at(b,lo), at(c,lo), at(d,lo))

    wx, joint, rear = -14.42, -2.73, 8.30
    front, east, lobby_back = -5.45, 11.88, 3.32
    radius = 2.65
    cx, cz = east-radius, front+radius

    def corner(extra=0):
        return [(cx+(radius+extra)*cos(-pi/2+i*pi/12),
                 cz+(radius+extra)*sin(-pi/2+i*pi/12)) for i in range(7)]

    def hall(extra=0):
        return [(joint-extra,front-extra)] + corner(extra) + [
            (east+extra,lobby_back+extra), (joint-extra,lobby_back+extra)]

    def chamfer(x, z, w, d, cut):
        l, r, f, b = x-w/2, x+w/2, z-d/2, z+d/2
        return [(l+cut,f),(r-cut,f),(r,f+cut),(r,b-cut),
                (r-cut,b),(l+cut,b),(l,b-cut),(l,f+cut)]

    m.prism(terrazzo, hall(), 0, level)
    box(stone,wx,joint,0,level,-2.52,rear)
    box(stone,joint,east,0,level,lobby_back,rear)
    box(stone,wx-.34,-8.60,0,level,-3.49,-2.52)
    box(terrazzo,-8.60,joint,0,level,front,-2.52)
    box(terrazzo,-8.60,-2.13,0,level,-7.21,front)
    box(terrazzo,1.22,3.95,0,level,-7.21,front)
    for z in (-6.22,-4.65):
        box(stone,-8.58,-2.74,level+.001,level+.004,z-.012,z+.012)
    outer_arc = [(3.95,front-1.04)] + corner(1.04) + [(east+1.04,lobby_back)]
    inner_arc = [(3.95,front)] + corner() + [(east,lobby_back)]
    m.prism(terrazzo, outer_arc + inner_arc[::-1], 0, level)

    # A flush crossing rises 130 mm over 1.76 m. Its flared shoulders meet the high kerb.
    zlow, zhigh, low = -7.21, front, .020
    def ramp_y(z):
        return low+(level-low)*(z-zlow)/(zhigh-zlow)
    for x0,x1,left,right in ((-2.13,-1.58,level,low),(-1.58,.67,low,low),
                              (.67,1.22,low,level)):
        a,b,c,d = (x0,left,zlow),(x1,right,zlow),(x1,level,zhigh),(x0,level,zhigh)
        m.tri(terrazzo,a,d,c)
        m.tri(terrazzo,a,c,b)
        m.quad(stone,(x0,0,zlow),a,b,(x1,0,zlow))
    for z in (-7.025,-6.91,-6.795):
        for i in range(15):
            m.cyl(amber,(-1.47+i*.144,ramp_y(z)+.006,z),.029,.011,8,top_radius=.022)
    box(drive,-8.59,3.93,0,low,-11.27,zlow)

    # Rounded glass prow. Full-height panes return round the corner to the ambulance wing.
    def lobby_pane(a, b):
        f = Face(a,b)
        f.block(stone,0,f.w,level,.31,.017,.19)
        f.block(steel,0,f.w,.305,.375,-.035,.16)
        f.pane(clear,0,f.w,.375,3.45,.077)
        f.pane(high_glass,0,f.w,3.515,4.71,.077)
        f.block(steel,0,f.w,3.43,3.52,-.030,.16)
        f.block(timber,0,f.w,4.61,4.76,-.065,.19)
        f.block(steel,-.038,.038,.31,4.67,-.043,.164)
        f.block(porcelain,.22,f.w-.22,1.04,1.085,.067,.074)

    front_points = [(1.58+(cx-1.58)*i/4,front) for i in range(5)]
    glass_line = front_points + corner()[1:] + [(east,-.59),(east,1.36),(east,lobby_back)]
    for a,b in zip(glass_line,glass_line[1:]):
        lobby_pane(a,b)
    box(brick,joint,joint+.26,level,4.72,front,-2.50)
    for za,zb in ((-2.50,1.65),(3.10,lobby_back)):
        box(render,joint,joint+.24,level,4.72,za,zb)
    box(render,joint,joint+.24,2.58,4.72,1.65,3.10)
    passage = Face((joint+.24,1.65),(joint+.24,3.10))
    for u in (.035,passage.w-.035):
        passage.block(timber,u-.035,u+.035,level,2.59,-.025,.245)
    passage.block(timber,0,passage.w,2.51,2.59,-.025,.245)

    # Main threshold returns 1.34 m behind the waiting room. Doors park behind fixed lights.
    entry_z = -4.11
    box(porcelain,joint,1.58,2.98,4.73,front,entry_z+.19)
    box(timber,1.43,1.58,level,3.01,front,entry_z+.17)
    entry = Face((joint,entry_z),(1.58,entry_z))
    entry.block(steel,0,entry.w,2.54,2.68,.005,.16)
    entry.pane(high_glass,.07,entry.w-.07,2.68,2.98,.09)
    for a,b,v in ((.09,1.10,.10),(entry.w-1.10,entry.w-.09,.10),
                  (.23,1.39,-.025),(entry.w-1.39,entry.w-.23,-.025)):
        entry.pane(clear,a,b,level+.055,2.52,v)
        for u in (a,b):
            entry.block(steel,u-.026,u+.026,level+.012,2.545,v-.032,v+.032)
        for y in (level+.055,2.50):
            entry.block(steel,a,b,y-.035,y+.035,v-.034,v+.034)
        entry.block(frost,a+.03,b-.03,1.105,1.165,v-.011,v-.005)
    entry.block(steel,.04,entry.w-.04,2.54,2.655,-.105,.004)
    entry.block(petrol,1.27,3.03,2.689,2.972,-.024,.048)
    entry.sign("MAIN ENTRY",2.15,2.825,-.037,1.47,.19)
    box(steel,-1.65,.53,level+.001,level+.011,entry_z-.38,entry_z-.27)
    for x in (-1.52,-1.17,-.82,-.47,-.12,.23,.47):
        box(stone,x-.021,x+.021,level+.011,level+.014,entry_z-.37,entry_z-.28)

    # The roof deck is split around the actual toplight opening above reception.
    out = hall(.28)
    ax,bx,az,bz = 2.18,7.44,-1.55,.36
    for x0,x1,z0,z1 in ((joint-.28,ax,front-.28,lobby_back+.28),
                         (ax,bx,front-.28,az),(ax,bx,bz,lobby_back+.28)):
        box(dark_roof,x0,x1,4.715,4.91,z0,z1)
    m.prism(dark_roof,[(bx,front-.28)]+corner(.28)+
            [(east+.28,lobby_back+.28),(bx,lobby_back+.28)],4.715,4.91)
    rim(hall(.33),hall(.17),4.707,5.073,porcelain,porcelain)
    rim(hall(.35),hall(.145),5.072,5.116,zinc,seam)
    for x in (ax,bx):
        box(petrol,x-.074,x+.074,4.88,5.154,az-.10,bz+.10)
    for z in (az,bz):
        box(petrol,ax+.074,bx-.074,4.88,5.154,z-.074,z+.074)
    midz = (az+bz)/2
    for i in range(6):
        a,b = ax+i*(bx-ax)/6, ax+(i+1)*(bx-ax)/6
        for za,ya,zb,yb in ((az,5.14,midz,5.65),(midz,5.65,bz,5.14)):
            m.quad(high_glass,(a,ya,za),(a,yb,zb),(b,yb,zb),(b,ya,za))
            m.beam(seam,(a,ya,za),(a,yb,zb),.073,.063)
            if i==5:
                m.beam(seam,(b,ya,za),(b,yb,zb),.073,.063)
    for x,z0,z1 in ((ax,bz,az),(bx,az,bz)):
        m.tri(frost,(x,5.14,z0),(x,5.65,midz),(x,5.14,z1))
    box(seam,ax-.05,bx+.05,5.61,5.69,midz-.05,midz+.05)
    box(maple,ax-.13,bx+.13,4.604,4.73,-.112,.055)

    # Tactile rear wall, curved accessible-height counter and the furnished waiting area.
    box(render,.02,east,level,4.72,lobby_back-.21,lobby_back)
    box(maple,.02,.15,level,2.78,lobby_back-.30,lobby_back+.02)
    box(render,joint,.02,2.74,4.72,lobby_back-.21,lobby_back)
    box(timber,.75,6.77,1.43,3.43,lobby_back-.24,lobby_back-.205)
    box(render,.87,6.64,1.53,3.32,lobby_back-.26,lobby_back-.237)
    m.sign("RECEPTION",(3.73,2.64,lobby_back-.274),3.38,.40,color="#346463")
    for k in range(9):
        x = .97+k*.66
        box(maple,x,x+.078,1.61,1.92,lobby_back-.28,lobby_back-.25)

    def counter_ring(expand):
        x0,x1,z0,z1 = 1.22-expand,6.16+expand,-.36-expand,.95+expand
        r = .55+expand
        center = (6.16-.55,-.36+.55)
        points = [(x0,z0)] + [(center[0]+r*cos(-pi/2+k*pi/12),
                               center[1]+r*sin(-pi/2+k*pi/12)) for k in range(7)]
        return points+[(x1,z1),(x0,z1)]
    m.prism(steel,counter_ring(-.045),level,.27)
    m.prism(maple,counter_ring(0),.27,1.04)
    m.prism(porcelain,counter_ring(.075),1.04,1.111)
    for i in range(20):
        x = 1.33+i*.212
        box(timber,x,x+.036,.30,1.006,-.383,-.358)
    box(maple,-.06,1.22,.25,.83,-.35,.76)
    box(porcelain,-.13,1.22,.829,.903,-.423,.84)
    box(steel,3.55,3.92,1.11,1.15,.22,.46)
    box(steel,3.69,3.77,1.15,1.34,.31,.38)
    box(steel,3.35,4.11,1.31,1.72,.295,.372)
    box(blue_glass,3.385,4.075,1.35,1.68,.372,.38)
    for x,z in ((2.34,-.03),(5.16,-.03),(8.88,-1.67)):
        m.cyl(steel,(x,3.97,z),.021,1.5,10)
        m.cyl(sage,(x,3.15,z),.41,.17,28,top_radius=.16)
        m.cyl(filament,(x,3.058,z),.38,.025,28)
    mosaic = Face((7.06,lobby_back-.226),(11.58,lobby_back-.226))
    mosaic.block(maple,0,mosaic.w,1.03,2.99,0,.052)
    mosaic.block(sage,.08,mosaic.w-.08,1.11,2.91,-.027,0)
    for mat,y,amplitude,phase,depth in ((opal,1.90,.32,.4,-.038),
                                        (teal,1.71,.31,1.8,-.051),
                                        (petrol,1.52,.17,-.6,-.064)):
        for i in range(14):
            a,b = .09+(mosaic.w-.18)*i/14,.09+(mosaic.w-.18)*(i+1)/14
            mosaic_low = 1.117
            m.quad(mat,mosaic.p(a,mosaic_low,depth),mosaic.p(a,y+amplitude*sin(1.23*a+phase),depth),
                   mosaic.p(b,y+amplitude*sin(1.23*b+phase),depth),mosaic.p(b,mosaic_low,depth))

    def waiting_seats(a, b, n):
        f = Face(a,b)
        f.block(steel,-.10,f.w+.10,.42,.49,-.10,.17)
        for u in (.29,f.w-.29):
            f.block(steel,u-.044,u+.044,level,.46,-.20,.22)
        step = f.w/n
        for i in range(n):
            u = (i+.5)*step
            f.block(maple,u-.33,u+.33,.50,.565,-.29,.29)
            f.block(linen,u-.317,u+.317,.561,.65,-.27,.26)
            m.beam(maple,f.p(u,.56,.235),f.p(u,.99,.33),.65,.082)
            m.beam(linen,f.p(u,.665,.211),f.p(u,.965,.274),.62,.079)
            for h in (-.295,.295):
                f.block(steel,u+h-.018,u+h+.018,.54,.79,-.205,-.13)
                f.block(maple,u+h-.028,u+h+.028,.767,.819,-.23,.20)
    waiting_seats((6.62,-3.88),(9.05,-3.88),3)
    waiting_seats((10.62,-.72),(10.62,-2.42),2)
    m.cyl(steel,(8.51,.366,-2.00),.11,.432,16)
    m.cyl(maple,(8.51,.61,-2.00),.48,.066,28)
    m.box(teal,(8.50,.653,-1.97),(.28,.019,.19),17)

    # Folded leaves cast distinct silhouettes through the curved side glazing.
    px,pz = 10.77,1.66
    m.cyl(porcelain,(px,.43,pz),.27,.56,24,top_radius=.38)
    m.cyl(steel,(px,.708,pz),.344,.020,24)
    for i in range(14):
        angle = i*2.39996
        h,reach = .61+.10*(i%5),.23+.065*(i%4)
        def leaf(r,y,w=0):
            return px+r*cos(angle)-w*sin(angle),.72+y,pz+r*sin(angle)+w*cos(angle)
        root,spine,tip = leaf(.07,0),leaf(reach*.70,h*.60),leaf(reach,h)
        left,right = leaf(reach*.54,h*.56,-.075),leaf(reach*.54,h*.56,.075)
        back = leaf(reach*.50,h*.57)
        for mat,a,b in ((teal,left,spine),(linen,spine,right),
                        (sage,right,back),(sage,back,left)):
            m.tri(mat,root,a,b)
            m.tri(mat,a,tip,b)

    # Sliding shutters shade the lower, etched glass. Upper lights stay exposed.
    def consulting(f, count, reverse=False):
        pitch = f.w/count
        for i in range(count):
            a,b = pitch*i,pitch*(i+1)
            l,r = a+.42,b-.42
            f.block(brick,a,l,level,4.08,-.006,.34)
            f.block(brick,r,b,level,4.08,-.006,.34)
            f.block(clinker,l,r,level,.97,.014,.32)
            f.block(porcelain,l-.065,r+.065,.92,1.016,-.12,.29)
            f.block(brick,l,r,3.15,4.08,0,.34)
            f.block(steel,l,r,1.012,3.155,.132,.24)
            f.block(frost,l+.065,r-.065,1.082,2.30,.096,.134)
            f.block(blue_glass,l+.065,r-.065,2.368,3.085,.096,.134)
            f.block(steel,(l+r)/2-.029,(l+r)/2+.029,1.055,3.11,.064,.149)
            f.block(seam,l-.015,r+.015,1.116,1.177,-.117,.012)
            f.block(petrol,l-.06,r+.06,2.831,2.911,-.158,.048)
            sw = min(1.11,(r-l)*.43)
            s = (r-sw-.094 if bool(i%2)^reverse else l+.094)
            for u in (s,s+sw):
                f.block(sage,u-.035,u+.035,1.16,2.85,-.244,-.137)
            for y in (1.18,2.81):
                f.block(sage,s,s+sw,y-.039,y+.039,-.244,-.137)
            for k in range(6):
                u = s+(k+.5)*sw/6
                m.box(zinc,f.p(u,1.995,-.187),(.119,1.58,.076),f.yaw+31)
            # Ceramic hood has a folded drip and two triangular bronze brackets.
            f.block(porcelain,l-.16,r+.16,3.18,3.30,-.69,.13)
            f.block(sage,l-.18,r+.18,3.18,3.25,-.73,-.67)
            for u in (l+.15,r-.15):
                m.beam(steel,f.p(u,2.88,-.018),f.p(u,3.18,-.56),.043,.063)
    clinical_front = Face((wx,-2.52),(-5.09,-2.52))
    clinical_west = Face((wx,rear),(wx,-2.52))
    clinical_back = Face((joint,rear),(wx,rear))
    for f,n,flip in ((clinical_front,3,False),(clinical_west,3,True),(clinical_back,3,True)):
        consulting(f,n,flip)
    box(brick,-5.09,joint,level,4.08,-2.52,-2.20)
    for lo,hi in ((lobby_back,5.22),(6.78,rear)):
        box(render,joint-.24,joint,level,4.08,lo,hi)
    box(render,joint-.24,joint,2.56,4.08,5.22,6.78)
    for i in range(3):
        a,b = wx+i*clinical_front.w/3,wx+(i+1)*clinical_front.w/3
        if i:
            box(render,a-.075,a+.075,level,3.99,-2.20,1.65)
        box(render,a,b-1.16,level,3.99,1.65,1.79)
        box(render,b-.16,b,level,3.99,1.65,1.79)
        box(render,b-1.16,b-.16,2.42,3.99,1.65,1.79)
        box(sage,b-1.14,b-.18,level,2.40,1.69,1.75)
        box(steel,b-.43,b-.27,1.11,1.15,1.748,1.819)
    box(dark_roof,wx-.12,joint+.02,3.985,4.105,-2.66,rear+.12)
    clinical_ring = [(wx-.16,-2.68),(joint+.05,-2.68),(joint+.05,rear+.16),(wx-.16,rear+.16)]
    clinical_inner = [(wx+.06,-2.46),(joint-.17,-2.46),(joint-.17,rear-.06),(wx+.06,rear-.06)]
    rim(clinical_ring,clinical_inner,4.085,4.312,porcelain,zinc)

    # Small roof lanterns bring indirect daylight to the internal consulting corridor.
    for x in (-11.55,-6.92):
        box(petrol,x-1.46,x+1.46,4.08,4.30,1.18,2.68)
        m.quad(blue_glass,(x-1.40,4.28,1.21),(x-1.40,4.79,1.21),
               (x+1.40,4.79,1.21),(x+1.40,4.28,1.21))
        for xx in (x-1.42,x+1.42):
            poly=[(xx,4.27,1.21),(xx,4.81,1.21),(xx,4.34,2.65),(xx,4.27,2.65)]
            m.quad(zinc,*(poly if xx>x else poly[::-1]))
        for u in (-1.42,0,1.42):
            box(seam,x+u-.026,x+u+.026,4.27,4.81,1.18,1.25)
        m.beam(zinc,(x,4.83,1.13),(x,4.34,2.71),2.99,.105)

    # The low diagnostic wing has its own sheltered arrival on the east elevation.
    east_face = Face((east,lobby_back),(east,rear))
    ew = east_face.w
    east_face.block(brick,0,.89,level,3.99,0,.34)
    east_face.block(brick,3.67,ew,level,3.99,0,.34)
    east_face.block(brick,.89,3.67,2.78,3.99,0,.34)
    east_face.block(steel,.89,3.67,level,2.78,.19,.27)
    for l,r in ((.97,2.26),(2.30,3.59)):
        east_face.block(petrol,l,r,level+.025,2.68,.102,.201)
        east_face.block(blue_glass,l+.10,r-.10,1.12,2.38,.082,.107)
        east_face.block(seam,l+.045,r-.045,.23,.54,.079,.102)
        east_face.block(steel,l+.10,r-.10,1.01,1.07,.041,.103)
    east_face.block(terracotta,.98,3.56,2.89,3.27,-.052,.08)
    east_face.sign("AMBULANCE",2.27,3.08,-.067,2.27,.26)
    east_face.block(filament,2.00,2.54,2.70,2.78,-.056,.08)

    rearface = Face((east,rear),(joint,rear))
    for l,r in ((0,5.23),(7.13,rearface.w)):
        rearface.block(brick,l,r,level,2.18,0,.31)
        rearface.block(brick,l,r,3.12,3.99,0,.31)
        rearface.block(steel,l,r,2.18,3.12,.07,.30)
        count = round((r-l)/1.15)
        for i in range(count):
            a,b = l+(r-l)*i/count,l+(r-l)*(i+1)/count
            rearface.block(frost,a+.055,b-.055,2.26,3.04,.046,.078)
        rearface.block(porcelain,l,r,2.10,2.19,-.12,.25)
    rearface.block(brick,5.23,7.13,2.59,3.99,0,.31)
    rearface.block(steel,5.23,7.13,level,2.59,.094,.24)
    for l,r in ((5.30,6.17),(6.20,7.06)):
        rearface.block(zinc,l,r,.19,2.49,.062,.105)
        rearface.block(steel,l+.18,r-.18,1.32,1.60,.045,.066)
        rearface.block(seam,l+.12,r-.12,.99,1.035,-.01,.066)
    rearface.block(steel,5.05,7.31,2.71,2.79,-.75,.18)
    rearface.block(stone,5.06,7.30,0,level,-.80,0)
    box(dark_roof,joint,east+.14,3.97,4.10,lobby_back,rear+.14)
    for z in (lobby_back+.1,rear+.10):
        box(porcelain,joint,east+.16,4.08,4.25,z-.065,z+.065)
    box(porcelain,east+.045,east+.175,4.08,4.25,lobby_back+.17,rear+.17)

    # Drop-off cover. A shallow barrel with rounded corners bears on forked glulam bents.
    xl,xr,zf,zb,rad = -8.48,3.92,-11.51,front-.02,.92
    def crown(z):
        u = 2*(z-zf)/(zb-zf)-1
        return 4.41+.45*(1-u*u)-.13*u
    def ends(z):
        edge = max(0,rad-min(z-zf,zb-z))
        inset = rad-sqrt(max(0,rad*rad-edge*edge))
        return xl+inset,xr-inset
    stops = sorted({zf,zb,*[zf+i for i in (.055,.18,.38,.64,.92,1.55,2.40,3.25)],
                    *[zb-i for i in (.055,.18,.38,.64,.92,1.55,2.40,3.25)]})
    for z0,z1 in zip(stops,stops[1:]):
        l0,r0 = ends(z0)
        l1,r1 = ends(z1)
        y0,y1 = crown(z0),crown(z1)
        m.quad(zinc,(l0,y0,z0),(l1,y1,z1),(r1,y1,z1),(r0,y0,z0))
        m.quad(maple,(l0,y0-.18,z0),(r0,y0-.18,z0),(r1,y1-.18,z1),(l1,y1-.18,z1))
        m.quad(petrol,(l0,y0-.18,z0),(l1,y1-.18,z1),(l1,y1,z1),(l0,y0,z0))
        m.quad(petrol,(r0,y0-.18,z0),(r0,y0,z0),(r1,y1,z1),(r1,y1-.18,z1))
    for z in (zf,zb):
        a,b=ends(z)
        f=Face((a,z),(b,z)) if z==zf else Face((b,z),(a,z))
        f.block(petrol,0,f.w,crown(z)-.44,crown(z),-.04,.074)
        if z==zf:
            f.sign("BAYSIDE CLINIC",f.w/2,crown(z)-.233,-.056,5.48,.33)
    # Ribs and their zinc hems follow the whole soffit. The ends at the glass are trimmed.
    bent_x = (-7.27,-2.42,2.69)
    for i in range(12):
        x = -7.46+i*.945
        for a,b in zip(stops,stops[1:]):
            m.beam(seam,(x,crown(a)+.011,a),(x,crown(b)+.011,b),.047,.042)
        for j in range(8):
            a,b = zf+.13+(zb-zf-.27)*j/8,zf+.13+(zb-zf-.27)*(j+1)/8
            m.beam(timber,(x,crown(a)-.263,a),(x,crown(b)-.263,b),.116,.174)
    for z in (-10.52,-5.88):
        y = crown(z)-.342
        box(timber,-8.13,3.56,y-.28,y,z-.122,z+.122)
        for x in bent_x:
            foot = low if z<-7 else level
            m.cyl(stone,(x,foot+.057,z),.224,.114,20)
            box(steel,x-.150,x+.150,foot+.105,foot+.37,z-.143,z+.143)
            box(timber,x-.133,x+.133,foot+.36,y-.25,z-.125,z+.125)
            for dx in (-.79,.79):
                m.beam(timber,(x,y-1.39,z),(x+dx,y-.23,z),.157,.19)
            box(steel,x-.167,x+.167,y-1.22,y-1.10,z-.148,z+.148)
    for x in (-5.06,-.20):
        box(petrol,x-.51,x+.51,4.348,4.418,-8.15,-7.99)
        box(filament,x-.46,x+.46,4.326,4.350,-8.128,-8.012)
        for xx in (x-.36,x+.36):
            m.cyl(steel,(xx,4.54,-8.07),.016,.26,8)
    for x in (-6.22,-4.68):
        box(stone,x-.14,x+.14,level,.57,-5.76,-5.27)
    for z in (-5.74,-5.63,-5.52,-5.41):
        box(timber,-6.59,-4.31,.565,.648,z,z+.09)
    for x in (-6.22,-4.68):
        m.beam(steel,(x,.48,-5.39),(x,.99,-5.28),.046,.058)
    box(timber,-6.59,-4.31,.806,.964,-5.33,-5.25)

    # Brick wayfinder with a flattened, chamfered lantern. Lenses face both approach routes.
    tx,tz,tw,td = -3.92,-2.60,2.30,2.02
    def tower_ring(w,d,cut=.28):
        return chamfer(tx,tz,w,d,cut)
    for mat,w,d,cut,lo,hi in (
            (clinker,tw+.12,td+.12,.30,level,.54),(brick,tw,td,.28,.54,6.24),
            (porcelain,tw+.16,td+.16,.32,6.24,6.43),(steel,tw-.08,td-.08,.25,6.43,6.55),
            (petrol,tw,td,.28,6.55,8.65),(seam,tw+.14,td+.14,.30,8.65,8.72),
            (porcelain,tw+.26,td+.26,.33,8.72,8.87)):
        m.prism(mat,tower_ring(w,d,cut),lo,hi)
    tower_cap=tower_ring(tw+.20,td+.20,.31)
    for a,b in zip(tower_cap,tower_cap[1:]+tower_cap[:1]):
        m.tri(zinc,(a[0],8.87,a[1]),(tx,9.06,tz),(b[0],8.87,b[1]))
    ring=tower_ring(tw,td)
    for ia in range(8):
        f=Face(ring[ia],ring[(ia+1)%8])
        if ia in (0,2):
            u,y=f.w/2,7.60
            f.block(opal,u-.192,u+.192,y-.631,y+.631,-.106,-.014)
            for a,b in ((u-.620,u-.192),(u+.192,u+.620)):
                f.block(opal,a,b,y-.185,y+.185,-.106,-.014)
        elif ia%2:
            f.block(sage,.065,f.w-.065,6.70,8.50,-.034,.022)
            f.block(opal,.131,f.w-.131,6.89,8.31,-.053,-.031)
        else:
            for i in range(5):
                f.block(zinc,.13,f.w-.13,6.81+i*.32,6.90+i*.32,-.098,.009)
    f=Face(ring[0],ring[1])
    for y in (4.72,5.03,5.34):
        f.block(clinker,.18,f.w-.18,y,y+.055,-.035,.016)

    # Through-running ambulance bay. The outer line of stanchions leaves a 4 m vehicle lane.
    x0,x1,z0,z1 = east-.12,17.34,2.99,9.36
    def amb_height(x):
        return 4.42-.036*(x-x0)
    skin=[(x0,amb_height(x0),z0),(x1,amb_height(x1),z0),
          (x1,amb_height(x1),z1),(x0,amb_height(x0),z1)]
    soffit=[(x,y-.195,z) for x,y,z in skin]
    m.quad(zinc,*skin[::-1])
    m.quad(porcelain,*soffit)
    for i in range(4):
        j=(i+1)%4
        m.quad(petrol,soffit[i],skin[i],skin[j],soffit[j])
    for i in range(8):
        z=z0+.24+i*.84
        m.beam(seam,(x0,amb_height(x0)+.012,z),(x1,amb_height(x1)+.012,z),.044,.038)
    af=Face((12.28,z0),(17.12,z0))
    af.block(terracotta,0,af.w,3.82,4.17,.012,.16)
    af.sign("AMBULANCE",af.w/2,4.00,-.002,3.22,.248)
    box(steel,16.78,16.98,3.80,4.055,z0+.02,z1-.035)
    for z in (z0+.39,z1-.39):
        box(stone,16.67,17.09,0,.27,z-.21,z+.21)
        box(petrol,16.765,16.995,.27,3.83,z-.11,z+.11)
        m.beam(petrol,(16.86,3.07,z),(15.85,4.06,z),.13,.14)
    m.prism(stone,[(east,lobby_back),(east+.98,lobby_back),(east+.98,8.47),(east,8.47)],0,level)
    # The van climbs onto a level unloading table. Its side door and the clinic
    # threshold share the same height through the full central bay.
    left,right = east+.98,17.17
    for a,b,lo,hi in ((2.64,4.40,.021,level),(4.40,7.60,level,level),(7.60,9.35,level,.021)):
        m.quad(drive,(left,lo,a),(left,hi,b),(right,hi,b),(right,lo,a))
        m.quad(stone,(left,0,a),(left,0,b),(left,hi,b),(left,lo,a))
        m.quad(stone,(right,0,a),(right,lo,a),(right,hi,b),(right,0,b))
    for z in (2.64,9.35):
        f=Face((left,z),(right,z)) if z<4 else Face((right,z),(left,z))
        f.pane(stone,0,f.w,0,.021,0)
    for z in (4.01,7.27):
        m.cyl(steel,(east+.64,.57,z),.073,.84,16)
        m.cyl(amber,(east+.64,.89,z),.078,.074,16)
    box(filament,13.27,14.58,4.10,4.158,5.80,6.00)
