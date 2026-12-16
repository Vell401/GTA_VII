"""Azahar, eight walk-up flats over a tandem carport on the inland side of the bay."""

from math import atan2, ceil, cos, degrees, sin, tau


TITLE = "Апартаменты Azahar"
CATEGORY = "Жильё"


def build(m):
    stucco = m.mat("Azahar custard stucco", "#f0e2bf", .87, finish="plaster")
    aqua = m.mat("Faded pool blue render", "#72b7ae", .85, finish="plaster")
    block = m.mat("Biscuit screen concrete", "#f2ddb5", .81, finish="concrete")
    slab = m.mat("Sand aggregate terrazzo", "#cfc1a6", .82, finish="concrete")
    drive = m.mat("Worn parking slab", "#878681", .94, finish="concrete")
    joint = m.mat("Expansion joint sealant", "#535c59", .93)
    paint = m.mat("Worn parking stripes", "#fff1d2", .83)
    felt = m.mat("Gravel cap sheet", "#b3afa2", .93, finish="concrete")
    wood = m.mat("Oiled red gum", "#a46d47", .64, finish="wood")
    teal = m.mat("Seagreen stove enamel", "#337878", .46, .22)
    dark = m.mat("Deep bronze steel", "#35474a", .49, .43)
    silver = m.mat("Mill aluminium", "#c5c6b8", .36, .57)
    gold = m.mat("Satin brass", "#d19644", .36, .54)
    white = m.mat("Old ivory enamel", "#fff1d2", .53, .09)
    amber = m.mat("Satsuma yellow ceramic", "#f4af39", .42, .08)
    clay = m.mat("Cotto red", "#c56646", .73)
    opal = m.mat("Warm opal cylinders", "#ffe4a8", .31, emission=.56)
    glass = m.mat("Bedroom glazing", "#567582", .22, .24)
    clear = m.mat("Azahar sliding glass", "#9dc5c7", .16, .08, alpha=.24)
    recess = m.mat("Shaded room plaster", "#405255", .93)
    linen = m.mat("Unbleached curtains", "#d8c8a9", .92)
    sage = m.mat("Sea mist upholstery", "#82a4a0", .88)
    soil = m.mat("Dark planter mix", "#5a493a", .92)
    green = m.mat("Agave shaded blades", "#496e55", .82, double_sided=True)
    tip = m.mat("Agave pale edges", "#91a862", .82, double_sided=True)

    def rect(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    # Facade coordinates run along each wall and inwards from the stucco face.
    def at(f, u, y, d):
        x, z, tx, tz = f
        return x + u*tx - d*tz, y, z + u*tz + d*tx

    def panel(f, mat, a, b, low, high, near, far):
        m.box(mat, at(f, (a+b)/2, (low+high)/2, (near+far)/2),
              (b-a, high-low, far-near), degrees(atan2(-f[3], f[2])))

    def pane(f, mat, a, b, low, high, depth):
        m.quad(mat, at(f,a,low,depth), at(f,a,high,depth),
               at(f,b,high,depth), at(f,b,low,depth))

    def wall(f, mat, left, right, y, ceiling, openings):
        edge = left
        for a,b,lo,hi in openings:
            pane(f,mat,edge,a,y,ceiling,0)
            if lo > y:
                pane(f,mat,a,b,y,lo,0)
            pane(f,mat,a,b,hi,ceiling,0)
            reveal = [(a,lo),(b,lo),(b,hi),(a,hi)]
            for i, (u,h) in enumerate(reveal):
                v,k = reveal[i-1]
                m.quad(mat,at(f,v,k,0),at(f,v,k,.24),at(f,u,h,.24),at(f,u,h,0))
            edge = b
        pane(f,mat,edge,right,y,ceiling,0)

    def rosette(x, y, z, size):
        for i in range(11):
            angle = i*2.40
            c, s = cos(angle), sin(angle)
            def leaf(r,h,w=0):
                return x+size*(r*c-w*s), y+size*h, z+size*(r*s+w*c)
            reach, height = .84-i*.064, .33+i*.068
            base = leaf(0,-.02)
            end = leaf(reach,height)
            mid = leaf(reach*.56,height*.54+.12)
            for side,mat in ((-.10,green),(.10,tip)):
                point = leaf(reach*.49,height*.54+.13,side)
                m.tri(mat,base,point,mid)
                m.tri(mat,mid,point,end)

    west, east = -10.55, 10.55
    front, back = -6.32, 5.28
    levels = ((3.00,5.82),(6.04,8.86))
    # Four clear drives continue through to the alley. Each V bears on the
    # stripe between cars. The straight middle posts leave room to open doors.
    bearings = (-10.05,-6.45,-2.85,.75,4.35)
    rect(drive,-10.84,5.16,0,.06,-7.50,7.50)
    # A continuous walking surface with a 75 mm chamfer at each approach.
    section = [(0,-7.50),(.075,-7.50),(.15,-7.425),(.15,7.425),(.075,7.50),(0,7.50)]
    left, right = [[(x,y,z) for y,z in section] for x in (5.16,10.81)]
    for i in range(len(section)):
        m.quad(slab,left[i-1],left[i],right[i],right[i-1])
    for i in range(2,len(section)):
        m.tri(slab,right[0],right[i-1],right[i])
        m.tri(slab,left[0],left[i],left[i-1])
    for z in (-5.53,.14,5.75):
        rect(teal,-10.90,5.24,2.52,2.75,z-.16,z+.16)
        for x in bearings:
            rect(slab,x-.25,x+.25,.06,.265,z-.24,z+.24)
            rect(dark,x-.20,x+.20,.265,.315,z-.19,z+.19)
            if z == .14:
                rect(teal,x-.12,x+.12,.315,2.52,z-.12,z+.12)
                rect(amber,x-.13,x+.13,.59,.73,z-.13,z+.13)
            else:
                for sign in (-1,1):
                    end = x+sign*.71
                    m.beam(teal,(x+sign*.055,.29,z),(end,2.52,z),.188,.141)
                    rect(dark,end-.137,end+.137,2.472,2.52,z-.125,z+.125)
    # Keep paint and sealant below the importer's .09 m² structural face limit.
    def stripe(mat, x0, x1, y, z0, z1):
        count = ceil((x1-x0)*(z1-z0)/.16)
        for i in range(count):
            a,b,c,d = x0,x1,z0,z1
            if x1-x0 > z1-z0:
                a,b = x0+(x1-x0)*i/count, x0+(x1-x0)*(i+1)/count
            else:
                c,d = z0+(z1-z0)*i/count, z0+(z1-z0)*(i+1)/count
            m.quad(mat,(a,y,c),(a,y,d),(b,y,d),(b,y,c))

    for x in bearings:
        for a,b in ((-7.32,-5.80),(-5.26,-.94),(1.22,5.48),(6.02,7.32)):
            stripe(paint,x-.038,x+.038,.064,a,b)
    for x in bearings[:-1]:
        for z in (-2.62,3.02):
            m.box(dark,(x+1.80,2.71,z),(1.16,.08,.23))
            m.box(opal,(x+1.80,2.648,z),(1.05,.044,.16))
    for z in (-6.22,-.92,1.20,6.52):
        stripe(joint,-10.83,5.16,.062,z-.008,z+.008)
    for x in (5.38,7.90,10.43):
        stripe(joint,x-.009,x+.009,.152,-7.425,7.425)
    for y,ceiling in levels:
        rect(stucco,-10.72,10.72,y-(.25 if y == 3 else .22),y,-6.65,6.88)
        rect(teal,-10.75,5.16,y-.178,y-.10,-6.71,-6.65)
        rect(slab,-10.73,10.73,y-.073,y+.004,6.88,6.93)

    # The common stair has a tall cast screen, set clear of the landings.
    # Alternating six-sided openings form four petals around each joint.
    for col in range(5):
        for row in range(16):
            x, y = 5.19+(col+.5)*.54, .43+(row+.5)*.56
            def cell(u,v):
                if (row+col) % 2:
                    u,v = -v,u
                return x+.54*u, y+.56*v
            outer = [cell(u,v) for u,v in ((-.5,-.5),(.1,-.5),(.5,-.5),
                                            (.5,.5),(-.1,.5),(-.5,.5))]
            hole = [cell(u,v) for u,v in ((-.425,-.425),(.103,-.383),(.383,-.103),
                                           (.425,.425),(-.103,.383),(-.383,.103))]
            for j in range(6):
                a,b = outer[j-1],outer[j]
                p,q = hole[j-1],hole[j]
                m.quad(block,(*a,-6.96),(*p,-6.96),(*q,-6.96),(*b,-6.96))
                m.quad(block,(*b,-6.76),(*q,-6.76),(*p,-6.76),(*a,-6.76))
                m.quad(block,(*p,-6.96),(*p,-6.76),(*q,-6.76),(*q,-6.96))
    for x in (5.19,7.89):
        rect(block,x-.052,x+.052,.15,9.41,-6.982,-6.60)
    rect(white,5.07,8.01,9.39,9.50,-7.016,-6.51)
    rect(block,5.12,7.96,.15,.43,-7.48,-6.57)
    rect(soil,5.22,7.86,.43,.439,-7.40,-6.99)
    for x,size in ((5.63,.43),(6.12,.26),(6.75,.41),(7.43,.37)):
        rosette(x,.44,-7.20,size)
    for y,high in ((.15,2.75),*levels):
        rect(aqua,5.13,7.97,y,high,-5.22,-5.04)
        rect(glass,5.39,7.73,y+.32,high-.19,-5.28,-5.22)
        rect(silver,6.53,6.59,y+.32,high-.19,-5.34,-5.25)
        for x in (5.17,7.91):
            rect(stucco,x-.07,x+.07,y,high,-6.62,-5.03)
        m.beam(dark,(5.29,y+.49,-5.88),(7.81,y+1.97,-5.88),.064)
        for i in range(4):
            m.box(dark,(5.33+i*.81,y+.245+i*.237,-5.88),(.042,.49+i*.474,.042))
        rect(opal,5.46,5.59,y+1.65,y+2.04,-5.43,-5.25)

    # A ribbed mahogany door, fixed glass side light and a bank of eight boxes.
    rect(stucco,5.16,10.16,.15,2.75,-5.02,6.29)
    for z in (-5.02,6.14):
        rect(stucco,10.16,10.48,.15,2.75,z,z+.15)
    rect(wood,7.96,10.48,.15,2.75,-5.81,-5.01)
    rect(slab,8.05,9.75,.15,.183,-6.19,-5.80)
    rect(dark,8.06,9.74,.183,2.51,-5.89,-5.79)
    rect(glass,8.12,8.50,.24,2.44,-5.91,-5.88)
    for y in (.70,1.29,1.88):
        rect(gold,8.12,8.50,y,y+.03,-5.941,-5.91)
    rect(wood,8.56,9.67,.208,2.445,-5.935,-5.884)
    for i in range(7):
        x = 8.64+i*.153
        rect(gold,x,x+.019,.32,2.44,-5.952,-5.935)
    rect(silver,8.58,9.65,.21,.33,-5.961,-5.935)
    for y in (.92,1.41):
        rect(gold,8.692,8.736,y,y+.043,-6.045,-5.928)
    rect(gold,8.69,8.74,.88,1.49,-6.08,-6.035)
    rect(dark,9.82,10.43,.87,1.69,-5.89,-5.81)
    for i in range(8):
        x, y = 9.85+i%2*.28, .90+i//2*.193
        rect(silver,x,x+.263,y,y+.175,-5.913,-5.889)
        rect(dark,x+.025,x+.238,y+.114,y+.135,-5.928,-5.913)
        rect(white,x+.028,x+.144,y+.041,y+.083,-5.925,-5.913)
    m.sign("714",(10.12,1.91,-5.826),.48,.19,color="#ffebbc")
    rect(wood,7.91,10.82,2.545,2.62,-7.44,-5.68)
    rect(white,7.86,10.88,2.62,2.765,-7.49,-5.66)
    rect(teal,7.85,10.89,2.635,2.683,-7.511,-7.482)
    m.cyl(dark,(9.12,2.504,-6.58),.17,.085,12)
    m.cyl(opal,(9.12,2.409,-6.58),.14,.11,12)

    # A raised tile sun marks the stair tower above the entrance.
    rect(aqua,7.96,east,2.765,9.62,-6.83,-5.91)
    rect(white,7.91,10.61,9.62,9.712,-6.89,-5.84)
    rect(teal,8.09,10.42,3.29,9.36,-6.874,-6.83)
    sx, sy = 9.255, 6.42
    for i in range(16):
        a = i*tau/16
        length = (1.95 if i == 4 else 1.58) if i%8 == 4 else (1.05 if i%2 == 0 else .78)
        def spoke(r,w):
            return sx+r*cos(a)-w*sin(a), sy+r*sin(a)+w*cos(a)
        outline = [spoke(.30,0),spoke(.49,-.072),spoke(length,0),spoke(.49,.072)]
        m.profile(amber if i%2 else white,outline,-6.988,-6.872)
    for radius,z,mat in ((.378,-7.018,gold),(.307,-7.063,amber)):
        m.profile(mat,[(sx+radius*cos(i*tau/20),sy+radius*sin(i*tau/20))
                       for i in range(20)],z,z+.15)
    m.sign("AZAHAR",(sx,4.06,-6.89),1.89,.38,color="#ffedc3")

    # The living rooms have short, enclosed interiors. Curtains, furniture and
    # the fixed and moving sashes sit on separate planes behind the reveals.
    def living(left, right, y, high, index):
        balcony = index%3 == 1
        z = -5.18 if balcony else front
        f = (0,z,1,0)
        center = (left+right)/2
        a,b = center-1.99,center+1.99
        lo,hi = y+(.06 if balcony else .72),y+2.40
        wall(f,stucco,left,right,y,high,[(a,b,lo,hi)])
        rect(recess,left,right,y,high,z+2.17,z+2.28)
        for u in (left,right-.063):
            rect(recess,u,u+.063,y,high,z+.22,z+2.17)
        for edge in (lo,hi):
            rect(dark,a,b,edge-.029,edge+.029,z+.087,z+.254)
        for u in (a,b):
            rect(dark,u-.035,u+.035,lo,hi,z+.086,z+.25)
        for j,(u,v) in enumerate(((a,center-.934),(center-.934,center+.934),(center+.934,b))):
            d = .19 if j == 1 else .126
            pane(f,clear,u,v,lo+.021,hi-.021,d)
            if j != 1:
                jamb = v if j == 0 else u
                rect(silver,jamb-.026,jamb+.026,lo,hi,z+.088,z+.218)
                rect(dark,jamb-.032,jamb+.032,y+1.27,y+1.54,z+.052,z+.096)
        if not balcony:
            rect(aqua,a-.27,b+.27,y+.045,lo-.067,z-.105,z+.01)
            rect(white,a-.31,b+.31,lo-.067,lo+.004,z-.215,z+.171)
            rect(teal,a-.33,b+.33,hi+.09,hi+.161,z-.507,z+.014)
            rect(white,a-.34,b+.34,hi+.102,hi+.177,z-.542,z-.507)
            for u in (a-.175,b+.175):
                m.beam(silver,(u,hi-.194,z-.012),(u,hi+.095,z-.423),.042)
        else:
            rect(silver,a-.05,b+.05,y,lo,z-.067,z+.182)

        draw = (.31,.19,.59,.22,.40,.14)[index]
        for start,width in ((a-.09,draw*4),(b+.09,-(.59 if index%2 else .31))):
            for fold in range(10):
                def cloth(k,h):
                    return start+width*k/10, h, z+.35+(k%2)*.084
                low = lo-.02
                verts = (cloth(fold,low),cloth(fold,hi),cloth(fold+1,hi),cloth(fold+1,low))
                m.quad(sage if index in (2,3) else linen,*(verts if width>0 else reversed(verts)))
        if index in (1,3,5):
            hem = hi-(.53 if index==3 else .29)
            pane(f,linen,a,b,hem,hi,.285)
            rect(silver,a,b,hem-.027,hem,z+.263,z+.299)
        # A low banquette and reading light are visible through one clear panel.
        fabric = (sage,clay,linen)[index%3]
        rect(wood,center-.97,center+.99,y+.13,y+.44,z+1.16,z+1.96)
        rect(fabric,center-.98,center+1,y+.44,y+1.09,z+1.66,z+1.95)
        rect(fabric,center-.98,center+1,y+.44,y+.56,z+1.10,z+1.67)
        x = center+1.27 if index%2 == 0 else center-1.31
        m.box(gold,(x,y+.75,z+1.45),(.034,1.50,.034))
        m.cyl(opal if index in (0,1,4) else linen,(x,y+1.57,z+1.45),.254,.34,9,.163)
        rect(wood,center-.56,center+.58,y+1.29,y+2.04,z+2.08,z+2.17)
        pane(f,(sage,linen,clay)[index%3],center-.51,center+.53,y+1.34,y+1.99,2.073)

    for level,(y,high) in enumerate(levels):
        for i,(a,b) in enumerate(((west,-5.31),(-5.31,-.07),(-.07,5.10))):
            living(a,b,y,high,3*level+i)
        for x in (-5.31,-.07):
            rect(stucco,x-.08,x+.08,y,high,-6.55,-5.13)
        rect(wood,-5.23,-.15,high-.044,high,-6.545,-5.18)
        # A recessed loggia splits the street elevation into two window pairs.
        for h,w,mat in ((.172,.043,teal),(.84,.043,teal),(1.044,.076,dark)):
            m.box(mat,(-2.69,y+h,-6.493),(5.10,w,w))
        for i in range(5):
            x = -5.19+i*1.25
            m.box(teal,(x,y+.52,-6.493),(.059,1.04,.059))
            if i < 4:
                for dx in (.18,.36,.54,.71,.89,1.07):
                    m.box(dark,(x+dx,y+.503,-6.493),(.025,.693,.025))
        x = -4.57 if level else -.79
        m.cyl(clay,(x,y+.22,-5.94),.18,.44,10,.281)
        m.cyl(soil,(x,y+.443,-5.94),.25,.014,10)
        rosette(x,y+.45,-5.94,.76)
        if level:
            m.cyl(dark,(-1.48,y+.38,-5.94),.046,.76,8)
            m.cyl(teal,(-1.48,y+.76,-5.94),.39,.06,12)
        else:
            rect(amber,-4.41,-3.78,y+.42,y+.49,-6.22,-5.68)
            rect(amber,-4.41,-3.78,y+.49,y+.94,-5.75,-5.68)
            for x in (-4.35,-3.84):
                for z in (-6.14,-5.77):
                    m.box(dark,(x,y+.21,z),(.041,.42,.041))

    # Bedrooms and utility windows have sash tracks, partly drawn roller blinds
    # and a shorter reveal than the plate glass in the living rooms.
    def sash(f, a, b, low, high, shade):
        pane(f,dark,a,b,low,high,.208)
        pane(f,glass,a+.053,b-.053,low+.046,high-.05,.201)
        mid = a+(b-a)*.53
        panel(f,silver,mid-.024,mid+.024,low,high,.13,.21)
        panel(f,white,a-.061,b+.061,low-.056,low+.015,-.094,.216)
        if shade:
            hem = high-(high-low)*(.38 if shade == 1 else .69)
            u,v = (a+.051,mid-.022) if shade == 1 else (mid+.022,b-.051)
            pane(f,linen if shade == 1 else sage,u,v,hem,high-.049,.182)
            panel(f,silver,u,v,hem-.029,hem,.158,.19)

    def service_door(f, a, y, mat):
        panel(f,dark,a,a+1.08,y,y+2.24,.15,.23)
        panel(f,mat,a+.053,a+1.027,y+.02,y+2.19,.114,.158)
        panel(f,silver,a+.81,a+.884,y+.88,y+1.113,.079,.12)
        panel(f,silver,a+.726,a+.87,y+.959,y+1.003,.038,.105)
        panel(f,slab,a-.04,a+1.12,y,y+.027,-.085,.129)

    for sign,f,start in ((1,(east,0,0,1),-5.91),(-1,(west,0,0,-1),-back)):
        end = back if sign==1 else -front
        for level,(y,high) in enumerate(levels):
            holes = [(-3.87,-1.47,y+.94,y+2.34),(-.51,.67,y+1.53,y+2.34),
                     (1.85,4.27,y+.94,y+2.34)]
            wall(f,stucco,start,end,y,high,holes)
            for i,hole in enumerate(holes):
                a,b,lo,hi = hole
                sash(f,*hole,(level+i+sign)%3)
                if i != 1:
                    panel(f,aqua,a-.12,b+.12,lo-.30,lo-.056,-.045,.012)
                    panel(f,teal,a-.17,b+.17,hi+.042,hi+.128,-.415,.017)
            if (sign==1) != bool(level):
                panel(f,slab,2.71,3.54,y+.412,y+.91,-.406,.01)
                pane(f,dark,2.77,3.49,y+.466,y+.839,-.412)
                for i in range(4):
                    h = y+.53+i*.083
                    panel(f,silver,2.79,3.47,h,h+.025,-.452,-.412)
                for u in (2.79,3.46):
                    m.beam(dark,at(f,u,y+.424,-.38),at(f,u,y+.199,0),.044)

    # A covered alley gallery serves four flats on each landing.
    gallery = (0,back,-1,0)
    for level,(y,high) in enumerate(levels):
        for i in range(4):
            u = west+i*5.275
            a,b = u+.47,u+2.23
            holes = [(a,a+1.08,y,y+2.24),(b,b+2.51,y+1.03,y+2.24)]
            wall(gallery,stucco,u,u+5.275,y,high,holes)
            service_door(gallery,a,y,(teal,wood,clay,teal)[(i+level)%4])
            pane(gallery,glass,a+.16,a+.43,y+1.11,y+2.07,.108)
            sash(gallery,*holes[1],(i+level)%3)
            m.box(dark,at(gallery,u+1.86,y+1.94,-.065),(.151,.29,.135))
            m.box(opal,at(gallery,u+1.86,y+1.94,-.151),(.114,.23,.087))
        for h,w,mat in ((.18,.042,teal),(.51,.033,silver),(.814,.042,teal),(1.04,.067,dark)):
            m.box(mat,(0,y+h,6.70),(21.16,w,w))
            for x in (west,east):
                m.box(mat,(x,y+h,5.984),(w,w,1.432))
        for i in range(17):
            x = west+i*21.1/16
            h = high-y if i%4 == 0 else 1.04
            w = .094 if i%4 == 0 else .052
            m.box(teal,(x,y+h*.5,6.70),(w,h,w))

    # Laundry, carport meters and a screened utility cabinet on the side wall.
    utility = (10.48,0,0,1)
    laundry = [(-4.25,-2.67,1.40,2.27),(-1.77,-.19,1.40,2.27),
               (.82,1.90,.15,2.39),(3.07,4.65,1.40,2.27)]
    wall(utility,stucco,-4.87,6.14,.15,2.75,laundry)
    for a,b in ((-4.94,.76),(1.96,6.23)):
        panel(utility,aqua,a,b,.15,1.01,-.039,0)
    for a,b,lo,hi in laundry:
        if lo == .15:
            service_door(utility,a,lo,teal)
        else:
            sash(utility,a,b,lo,hi,1)
            panel(utility,white,a-.15,b+.15,2.32,2.41,-.46,.01)
    rect(dark,9.52,10.36,.98,2.40,6.29,6.41)
    for h in range(8):
        m.box(silver,(9.94,1.104+h*.166,6.42),(.76,.069,.085))
    for z in (-3.11,-2.46,-1.81,-1.16):
        rect(silver,4.98,5.16,.71,1.78,z-.28,z+.28)
        rect(dark,4.965,4.98,.96,1.67,z-.23,z+.23)
        for y in (1.139,1.494):
            for radius,x,mat in ((.14,4.92,silver),(.104,4.895,glass)):
                ring = [(x,y+radius*cos(i*tau/10),z+radius*sin(i*tau/10)) for i in range(10)]
                for i in range(10):
                    m.tri(mat,(x,y,z),ring[i],ring[i-1])
                    back_x = 4.99 if mat == silver else 4.92
                    m.quad(mat,ring[i-1],ring[i],(back_x,*ring[i][1:]),(back_x,*ring[i-1][1:]))
            pane((5.16,0,0,-1),white,-z-.059,-z+.059,y-.01,y+.042,-.27)
        for a,b in ((.15,.71),(1.78,2.75)):
            m.cyl(silver,(5.082,(a+b)/2,z),.039,b-a,7)
    rect(teal,5.068,5.16,.15,2.48,1.27,3.84)
    for z in (1.93,3.18):
        rect(wood,5.04,5.068,.26,2.37,z-.586,z+.586)
        rect(silver,4.984,5.04,1.12,1.17,z-.189,z+.189)

    # Built-up flat roof with a low folded drip edge, gravel and service curbs.
    # Leave the top of the light well open behind the highest course of blocks.
    for mat,x,lo,hi,z0,z1 in ((wood,10.97,8.86,8.923,-6.69,7.13),
                              (teal,11.00,8.923,9.029,-6.73,7.16),
                              (white,11.03,9.029,9.17,-6.755,7.195),
                              (felt,10.89,9.17,9.21,-6.62,7.05)):
        m.prism(mat,[(-x,z0),(5.24,z0),(5.24,-5.35),(7.84,-5.35),
                     (7.84,z0),(x,z0),(x,z1),(-x,z1)],lo,hi)
    for a,b in (((-10.49,-6.22),(5.15,-6.22)),((-10.49,-6.22),(-10.49,6.67)),
                ((-10.49,6.67),(10.47,6.67)),((10.47,6.67),(10.47,-5.92))):
        for mat,y,w,h in ((stucco,9.345,.16,.27),(silver,9.50,.219,.044)):
            m.beam(mat,(a[0],y,a[1]),(b[0],y,b[1]),w,h)
    for x,z in ((-5.67,1.34),(4.30,2.74)):
        m.box(dark,(x,9.285,z),(1.61,.15,1.09))
        m.box(slab,(x,9.659,z),(1.78,.598,1.21))
        m.box(silver,(x,9.993,z),(1.84,.07,1.27))
        m.box(dark,(x,9.66,z-.618),(1.51,.448,.038))
        for i in range(4):
            m.box(silver,(x,9.498+i*.108,z-.646),(1.45,.034,.054))
        m.cyl(dark,(x+.31,10.052,z),.412,.048,16)
        for angle in (0,45,90,135):
            m.box(silver,(x+.31,10.084,z),(.78,.024,.027),angle)
        m.cyl(silver,(x+.31,10.104,z),.092,.047,8)
    for x,z in ((-8.68,4.71),(-.89,-1.47),(8.64,.12)):
        m.cyl(dark,(x,9.24,z),.244,.06,8)
        m.cyl(silver,(x,9.494,z),.109,.45,10)
        m.cyl(silver,(x,9.78,z),.213,.13,10,.087)
    for x,z in ((-10.64,4.84),(10.64,-4.71)):
        m.cyl(teal,(x,6.16,z),.072,6.41,8)
        for h in (3.22,5.91,8.71):
            m.box(silver,(x,h,z),(.22,.069,.17))
    for x in (bearings[1],bearings[3]):
        m.cyl(teal,(x,5.066,6.82),.068,8.63,8)
        m.beam(teal,(x,.78,6.82),(x,.36,7.21),.136)
        m.box(slab,(x,.146,7.177),(.43,.172,.51))
