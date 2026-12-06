"""Bluefin, a small quay market built around a boat-roofed public passage."""

from math import cos, pi, radians, sin, tau
from random import Random


TITLE = "Рыбный рынок Bluefin"
CATEGORY = "Магазин"


def build(m):
    navy = m.mat("Deep Pacific blue enamel", "#264e67", .49, .15)
    blue = m.mat("Bluefin folded metal roof", "#5687a3", .46, .32)
    rib = m.mat("Blue zinc seam caps", "#81a5af", .43, .38)
    wing = m.mat("Salt faded zinc on aisles", "#a4bcb5", .58, .28)
    butter = m.mat("Ochre shutter paint", "#e7ae56", .66)
    cream = m.mat("Cream signwriter enamel", "#f7e8c8", .47)
    red = m.mat("Signal vermilion", "#b94f39", .51)
    post = m.mat("Oiled redwood posts", "#a46641", .76, finish="wood")
    fir = m.mat("Honey Douglas fir", "#c18e60", .72, finish="wood")
    dark = m.mat("Tarred timber and iron", "#364749", .66, .15)
    steel = m.mat("Salt washed stainless", "#acc0bd", .37, .56)
    tile = m.mat("Ocean blue ceramic", "#377f88", .31)
    mint = m.mat("Pale green glazed tile", "#a5c9b9", .37)
    white = m.mat("Warm milk glazed tile", "#e1e3cc", .36)
    grout = m.mat("Pearl grey grout", "#98a89d", .81)
    wall = m.mat("Limewashed market walls", "#dfcdb1", .84, finish="plaster")
    floor = m.mat("Shell aggregate floor", "#c7b9a2", .79, finish="concrete")
    sky = m.mat("Tide glass lantern", "#8dbfc7", .24, .12, alpha=.42)
    opal = m.mat("Opal pendant diffusers", "#ffdf9d", .30, emission=.48)
    ice = [m.mat("Crushed ice " + name, color, .30) for name, color in (
        ("clear blue", "#b8d7dc"), ("frost", "#eef4e9"), ("sea mist", "#d0e6e5"))]
    fish_blue = m.mat("Albacore dorsal blue", "#426e84", .36, .12)
    silver = m.mat("Silvery albacore flanks", "#adbec0", .34, .27)
    belly = m.mat("Pearl fish bellies", "#e3d8ba", .46, .12)
    coral = m.mat("Vermilion rockfish skin", "#c4674c", .41)
    copper = m.mat("Dungeness shell", "#ad7051", .52)
    flesh = m.mat("Salmon fillet flesh", "#ec9770", .52)
    shell = m.mat("Pacific oyster shells", "#828e84", .68)
    rng = Random(1883)

    def slab(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    def edge(mat, a, b, width, depth=None):
        m.beam(mat, a, b, width, depth)

    def lifted(p, dy):
        return p[0], p[1]+dy, p[2]

    def ramp(upper):
        lower = [(x,0,z) for x,_,z in upper]
        m.quad(floor, *upper)
        m.quad(floor, *reversed(lower))
        for i in range(4):
            m.quad(floor, upper[i-1], lower[i-1], lower[i], upper[i])

    outline = [(-6.60,-5.18), (6.60,-5.18), (6.86,-4.92), (6.86,4.65),
               (6.54,4.97), (-6.54,4.97), (-6.86,4.65), (-6.86,-4.92)]
    m.prism(floor, outline, 0, .11)
    for z0,z1,y0,y1 in ((-6.62,-5.18,.008,.11),(4.97,6.41,.11,.008)):
        ramp([(-1.76,y0,z0),(-1.76,y1,z1),(1.76,y1,z1),(1.76,y0,z0)])
    for x in (-1.71,1.71):
        slab(tile,x-.024,x+.024,.109,.115,-5.17,4.96)
    for x in (-4.47,4.47):
        slab(dark,x-1.63,x+1.63,.11,.118,-4.72,-4.61)
        for j in range(24):
            slab(steel,x-1.60+j*.137,x-1.55+j*.137,.118,.123,-4.716,-4.614)

    # A raised, pointed timber vault is cut back at the shoulders like a boat's bow.
    # The low side roofs discharge outwards below its two continuous clerestories.
    half_chines = [(0,6.66),(.61,6.53),(1.22,6.30),(1.80,5.97),
                   (2.24,5.61),(2.60,5.20),(2.85,4.83)]
    chines = [(-x,y) for x,y in reversed(half_chines[1:])] + half_chines

    def vault(x, h, t):
        bow = 1-abs(x)/2.85
        fore, aft = -4.79-1.12*bow, 4.95+.40*bow
        lift = bow*(.45*max(0,1-t/.24)+.14*max(0,1-(1-t)/.18))
        return x, h+lift, fore+(aft-fore)*t

    def roof_skin(stations, thickness, top, fascia):
        for row, nxt in zip(stations,stations[1:]):
            for i in range(len(row)-1):
                a,b,c,d = row[i],nxt[i],nxt[i+1],row[i+1]
                for tri in ((a,b,c),(a,c,d)):
                    m.tri(top,*tri)
                    m.tri(fir,*(lifted(p,-thickness) for p in reversed(tri)))
        boundary = (stations[0]+[r[-1] for r in stations[1:]]+
                    list(reversed(stations[-1][:-1]))+[r[0] for r in reversed(stations[1:-1])])
        for a,b in zip(boundary,boundary[1:]+boundary[:1]):
            m.quad(fascia,a,b,lifted(b,-thickness),lifted(a,-thickness))
            edge(cream,lifted(a,-thickness*.74),lifted(b,-thickness*.74),.045,.040)

    roof_skin([[vault(x,h,t) for x,h in chines] for t in (0,.24,.82,1)],.22,blue,navy)
    for i in range(1,13):
        section = [lifted(vault(x,h,i/13),.017) for x,h in chines]
        for a,b in zip(section,section[1:]):
            edge(rib,a,b,.029,.041)
    for a,b in zip((0,.24,.82),(.24,.82,1)):
        edge(rib,lifted(vault(0,6.66,a),.020),lifted(vault(0,6.66,b),.020),.13,.052)

    for side in (-1,1):
        roof_line = sorted([(side*2.39,4.47),(side*6.96,3.61)])
        roof_skin([[(x,y,z) for x,y in roof_line] for z in (-4.77,4.99)],.17,wing,navy)
        for i in range(1,13):
            z = -4.77+9.76*i/13
            edge(rib,(side*2.40,4.477,z),(side*6.94,3.625,z),.038,.052)
        for y in (4.48,5.17):
            m.box(navy,(side*2.42,y,.12),(.12,.10,8.94))
        for i in range(8):
            za,zb = -4.32+i*1.11,-4.32+(i+1)*1.11
            m.box(sky,(side*2.42,4.83,(za+zb)/2),(.038,.64,zb-za-.056))
            m.box(fir,(side*2.42,4.83,za),(.14,.73,.083))
        m.box(fir,(side*2.42,4.83,4.56),(.14,.73,.083))
        m.box(navy,(side*6.52,3.52,.12),(.20,.25,8.95))
        m.box(fir,(side*2.42,4.31,.12),(.25,.26,8.95))

    for z in (-4.25,-1.34,1.55,4.50):
        # Four laminated arch ribs land on inner posts. The steel ties stay over the passage.
        points = [(x,y-.31,z) for x,y in chines if abs(x)<=2.60]
        for a,b in zip(points,points[1:]):
            edge(post,a,b,.19,.19)
        edge(steel,(-2.39,4.43,z),(2.39,4.43,z),.050)
        edge(steel,(0,4.43,z),(0,6.34,z),.037)
        for side in (-1,1):
            x = side*2.43
            edge(post,(x,.11,z),(x,5.20,z),.21,.23)
            edge(fir,(side*2.49,4.28,z),(side*6.54,3.52,z),.18,.19)
            edge(fir,(side*2.46,3.69,z),(side*3.48,4.07,z),.13,.14)
            if z in (-4.25,4.50):
                m.box(navy,(x,.52,z),(.39,.82,.39))
                m.box(tile,(x,.57,z),(.42,.55,.42))
                m.box(cream,(x,.92,z),(.43,.066,.43))
    for side in (-1,1):
        for z in (-4.25,.24,4.50):
            x=side*6.50
            m.box(post,(x,1.825,z),(.22,3.43,.25))
            m.box(navy,(x,.38,z),(.32,.54,.33))
            m.box(cream,(x,.63,z),(.33,.068,.34))
            for dz in ((.72,) if z<0 else (-.72,) if z>1 else (-.72,.72)):
                edge(fir,(x,2.88,z),(x,3.48,z+dz),.13,.15)

    for z in (-4.23,4.48):
        hub = (0,4.57,z)
        upper = [(x,y-.27,z) for x,y in chines if abs(x)<=2.60]
        for a,b in zip(upper,upper[1:]):
            m.tri(sky,hub,b,a)
        for p in upper[::2]:
            edge(fir,hub,p,.072,.088)
        m.box(post,(0,4.48,z),(5.14,.20,.21))
        for side in (-1,1):
            m.tri(sky,hub,(side*2.60,4.58,z),(side*2.60,4.93,z))

    # The brand is a painted cut-metal tuna above a clipped marine signboard.
    def signboard(mat, x, y, w, h, z0, z1, bevel):
        m.profile(mat,[(x-w/2+bevel,y-h/2),(x+w/2-bevel,y-h/2),
                       (x+w/2,y-h/2+bevel),(x+w/2,y+h/2-bevel),
                       (x+w/2-bevel,y+h/2),(x-w/2+bevel,y+h/2),
                       (x-w/2,y+h/2-bevel),(x-w/2,y-h/2+bevel)],z0,z1)

    for x in (-1.69,1.69):
        edge(dark,(x,4.48,-5.09),(x,5.87,-5.09),.068)
        edge(dark,(x,5.77,-5.09),(x,5.77,-4.28),.077)
    signboard(cream,0,4.03,4.72,1.22,-5.19,-5.04,.24)
    signboard(navy,0,4.03,4.59,1.10,-5.218,-5.185,.21)
    m.sign("BLUEFIN",(0,4.20,-5.233),3.94,.64,color="#fff0d3")
    m.sign("FISH MARKET",(0,3.70,-5.234),2.19,.236,color="#ffcc78")
    m.box(navy,(0,4.78,-5.09),(.13,.60,.12))
    sx,sy = .02,5.19
    tuna = [(-.90,.03),(-1.27,.39),(-.76,.15),(-.48,.21),(-.10,.25),(.12,.59),
            (.20,.26),(.56,.23),(.86,.12),(1.10,-.01),(.89,-.12),(.48,-.22),
            (.14,-.24),(-.10,-.36),(-.09,-.23),(-.53,-.17),(-.77,-.09),(-1.28,-.38)]
    def emblem(mat, pts, near, far):
        m.profile(mat,[(sx+1.13*x,sy+1.13*y) for x,y in pts],near,far)
    emblem(cream,tuna,-5.222,-5.09)
    emblem(blue,[(-1.20,.31),(-.75,.118),(-.45,.177),(-.073,.228),(.107,.51),
                 (.173,.226),(.54,.196),(.80,.104),(.98,.009),(.56,.038),(.18,.041),
                 (-.37,-.039),(-.75,.013)],-5.238,-5.220)
    emblem(navy,[(.22,.056),(.44,.003),(.16,-.089),(-.04,-.10)],-5.246,-5.22)
    emblem(navy,[(.72,.086),(.769,.047),(.725,.012),(.682,.048)],-5.25,-5.22)

    # Paired counter shutters hinge at the upper rail, folding into two deep canopies.
    # Every bay has both leaves, hinge knuckles, front latch and supporting stays.
    def shutter(cx, pose):
        width = 3.85
        hinge = (-4.33,3.27)
        elbow = (-5.45,3.10+pose)
        nose = (-6.54,2.72+pose*1.75)
        for k,((za,ya),(zb,yb)) in enumerate(zip((hinge,elbow),(elbow,nose))):
            pitch = 6
            for j in range(pitch):
                t0,t1 = j/pitch,(j+1)/pitch
                pz = za+(zb-za)*t0
                qz = za+(zb-za)*t1
                py = ya+(yb-ya)*t0
                qy = ya+(yb-ya)*t1
                edge(butter if j%3!=1 else cream,(cx-width/2,py,pz),
                     (cx+width/2,py,pz),.056,.058)
                face=[(cx-width/2,py,pz),(cx+width/2,py,pz),
                      (cx+width/2,qy,qz),(cx-width/2,qy,qz)]
                m.quad(butter,*face)
                m.quad(fir,*(lifted(p,-.054) for p in reversed(face)))
                if j==pitch-1:
                    m.quad(post,face[3],face[2],lifted(face[2],-.054),lifted(face[3],-.054))
            for dx in (-width/2,width/2):
                edge(navy,(cx+dx,ya,za),(cx+dx,yb,zb),.084,.097)
            for dx in (-1.08,1.08):
                edge(fir,(cx+dx,ya-.062,za),(cx+dx,yb-.062,zb),.088,.062)
            if k==0:
                for dx in (-1.56,0,1.56):
                    edge(steel,(cx+dx-.14,yb+.025,zb),(cx+dx+.14,yb+.025,zb),.072)
        edge(red,(cx-width/2,nose[1],nose[0]),(cx+width/2,nose[1],nose[0]),.116,.14)
        for dx in (-1.80,1.80):
            edge(steel,(cx+dx,2.21,-4.27),(cx+dx,elbow[1]-.033,elbow[0]),.047)
            m.box(navy,(cx+dx,2.25,-4.27),(.105,.18,.12))
        m.box(steel,(cx,nose[1]-.085,nose[0]),(.22,.085,.074))
    for side in (-1,1):
        x=side*4.46
        shutter(x,.11 if side>0 else -.035)
        m.box(navy,(x,3.34,-4.27),(4.03,.22,.21))
        for outer in (-1,1):
            m.box(post,(x+outer*1.94,2.15,-4.24),(.11,2.28,.14))

    # Opaque side and rear rooms flank a clear route between the quay and the street.
    # Openings pass through the walls, including the receiving door and the prep hatch.
    for s in (-1,1):
        x0,x1 = sorted((s*2.36,s*6.53))
        c=(x0+x1)/2
        for a,b in ((x0,c-.96),(c+.96,x1)):
            slab(wall,a,b,.11,3.55,4.48,4.68)
        slab(wall,c-.96,c+.96,.11,2.27,4.48,4.68)
        slab(wall,c-.96,c+.96,3.10,3.55,4.48,4.68)
        m.box(sky,(c,2.69,4.54),(1.83,.75,.040))
        for x in (c-.945,c,c+.945):
            m.box(navy,(x,2.69,4.59),(.082,.83,.11))
        for y in (2.25,3.11):
            m.box(fir,(c,y,4.62),(2.05,.093,.23))
        slab(tile,x0,x1,.12,.58,4.663,4.714)
        m.profile(wall,[(x0,3.48),(x1,3.48),
                       (x1,4.30-(abs(x1)-2.36)*.188),
                       (x0,4.30-(abs(x0)-2.36)*.188)],4.49,4.66)
        for x in (s*1.88,s*2.15):
            m.box(fir,(x,1.32,4.51),(.072,2.42,.09))
        m.box(navy,(s*2.01,2.49,4.51),(.37,.10,.12))
        m.box(navy,(s*2.01,.22,4.51),(.37,.11,.12))

    slab(wall,-6.59,-6.37,.11,3.55,.18,4.51)
    slab(tile,-6.63,-6.57,.12,.62,.18,4.51)
    slab(navy,-6.56,-6.44,.89,.98,-4.22,.18)
    for z in (-3.31,-1.88,-.49):
        m.box(fir,(-6.50,.52,z),(.10,.74,.075))
    for side in (-1,1):
        x=side*6.52
        m.box(fir,(x,3.15,-1.98),(.13,.13,4.36))
        m.box(fir,(x,2.71,-1.98),(.13,.09,4.36))
        for z in (-3.13,-2.01,-.88):
            m.box(fir,(x,2.94,z),(.11,.40,.073))
        m.box(sky,(x,2.94,-1.98),(.035,.38,4.33))

    for za,zb in ((.19,1.47),(3.48,4.52)):
        slab(wall,6.36,6.59,.11,3.56,za,zb)
        slab(tile,6.586,6.624,.13,.73,za,zb)
    slab(wall,6.36,6.59,2.52,3.56,1.47,3.48)
    for z in (1.48,3.47):
        m.box(navy,(6.52,1.31,z),(.20,2.40,.10))
        m.box(dark,(6.657,.44,z),(.16,.53,.18))
    for j in range(4):
        m.box(wing,(6.52,2.26+j*.080,2.475),(.13,.076,1.88))
    m.box(navy,(6.54,2.59,2.48),(.27,.19,2.22))
    edge(steel,(6.57,2.99,1.21),(7.35,2.76,1.21),.085)
    edge(steel,(6.57,2.99,3.74),(7.35,2.76,3.74),.085)
    m.box(blue,(6.99,2.76,2.475),(.99,.098,2.77))
    m.box(cream,(6.614,3.17,2.49),(.06,.40,2.01))
    m.sign("RECEIVING",(6.654,3.17,2.49),1.75,.237,-90,"#315366")
    slab(floor,6.86,7.03,0,.11,1.17,3.54)
    slab(floor,6.86,7.53,0,.11,3.54,4.52)
    ramp([(7.03,.11,1.25),(7.03,.11,3.54),(8.47,.008,3.54),(8.47,.008,1.25)])
    for a,b in ((2.42,3.46),(5.97,6.48)):
        slab(wall,a,b,.11,3.34,.83,1.00)
    slab(wall,3.46,5.97,.11,1.12,.83,1.00)
    slab(wall,3.46,5.97,2.5,3.34,.83,1.00)
    m.box(steel,(4.715,1.13,.85),(2.72,.089,.51))
    m.box(fir,(4.715,2.48,.86),(2.68,.095,.23))
    slab(wall,2.36,2.53,.11,3.33,2.96,4.49)

    # Green-and-ivory ceramic courses have real mortar joints and a broken blue tide band.
    def tiled_back(x0,x1):
        for row in range(8):
            xa=x0-(.21 if row%2 else 0)
            col=0
            while xa<x1:
                a,b=max(xa,x0)+.0065,min(xa+.42,x1)-.0065
                if b>a:
                    y=.18+.259*row
                    mat = tile if row==(4 if col%7 in (2,3) else 5) else mint if row<2 else white
                    front=4.461
                    m.quad(mat,(a,y,front),(a,y+.246,front),(b,y+.246,front),(b,y,front))
                xa+=.42
                col+=1
        slab(steel,x0-.018,x1+.018,2.239,2.277,4.456,4.51)
    for x0,x1 in ((-6.37,-2.51),(2.56,6.36)):
        slab(grout,x0,x1,.16,2.26,4.47,4.495)
        tiled_back(x0,x1)

    # The fishmonger's booth has a low writing shelf with clear knee space and an open side.
    slab(navy,-6.24,-3.87,.15,.90,1.63,2.22)
    slab(fir,-6.27,-3.85,.90,1.015,1.55,2.27)
    slab(fir,-3.85,-2.59,.858,.939,1.55,2.27)
    slab(tile,-3.84,-2.61,.12,.859,2.13,2.25)
    for x in (-6.14,-4.97,-3.97):
        m.box(fir,(x,.52,1.606),(.071,.72,.066))
    for x in (-6.22,-2.54):
        m.box(post,(x,1.50,1.66),(.13,2.78,.14))
    signboard(navy,-4.38,2.63,3.56,.41,1.57,1.71,.075)
    m.sign("WEIGH & WRAP",(-4.38,2.63,1.558),2.41,.232,color="#fff0d3")
    slab(navy,-6.24,-2.69,.13,.95,3.74,4.43)
    slab(steel,-6.28,-2.66,.95,1.025,3.69,4.45)
    slab(fir,-6.03,-4.78,1.024,1.095,3.74,4.31)
    slab(dark,-4.37,-3.63,1.021,1.032,3.79,4.18)
    for a,b in (((-4.02,1.04,4.28),(-4.02,1.45,4.28)),
                ((-4.02,1.45,4.28),(-4.02,1.50,4.14)),
                ((-4.02,1.50,4.14),(-4.02,1.42,4.03))):
        edge(steel,a,b,.046)
    for x in (-5.82,-3.41):
        edge(steel,(x,1.62,4.44),(x,1.84,4.10),.049)
    m.box(fir,(-4.64,1.84,4.22),(3.36,.081,.43))
    for i,x in enumerate((-5.86,-5.54,-5.22,-4.17,-3.80)):
        m.cyl(cream if i<3 else tile,(x,1.98,4.19),.103,.21,10,top_radius=.125)

    def disk_front(mat,x,y,z0,z1,r):
        m.profile(mat,[(x+r*cos(tau*i/28),y+r*sin(tau*i/28)) for i in range(28)],z0,z1)
    x,z = -5.24,1.89
    m.box(navy,(x,1.071,z),(.70,.114,.45))
    m.box(fir,(x,1.225,z),(.22,.22,.20))
    disk_front(navy,x,1.43,z-.155,z+.064,.258)
    disk_front(cream,x,1.43,z-.168,z-.154,.224)
    for j in range(11):
        a = radians(-24+j*22.8)
        edge(navy,(x+.155*cos(a),1.43+.155*sin(a),z-.176),
             (x+.196*cos(a),1.43+.196*sin(a),z-.176),.013)
    edge(red,(x-.03,1.397,z-.187),(x+.114,1.577,z-.187),.019)
    m.cyl(steel,(x,1.724,z+.034),.16,.11,16,top_radius=.34)
    m.cyl(steel,(x,1.785,z+.034),.358,.028,16)

    def crate(cx,y,cz,w,d):
        m.box(navy,(cx,y+.042,cz),(w,.084,d))
        for side in (-1,1):
            for h in (.145,.303):
                m.box(tile,(cx,y+h,cz+side*(d/2-.025)),(w,.12,.052))
            m.box(tile,(cx+side*(w/2-.03),y+.207,cz),(.061,.32,d-.10))
            for dx in (-1,1):
                m.box(mint,(cx+dx*(w/2-.068),y+.202,cz+side*(d/2-.044)),(.085,.35,.077))
        m.box(steel,(cx,y+.365,cz-d/2),(.25,.045,.065))
    for cx,cz,count in ((7.12,4.04,2),(5.81,3.82,3),(3.34,4.12,2)):
        for j in range(count):
            crate(cx,.11+j*.375,cz,.73,.60)
    m.box(steel,(4.40,.95,3.88),(1.24,.075,.68))
    for x in (3.90,4.90):
        for zz in (3.61,4.15):
            m.box(steel,(x,.54,zz),(.06,.83,.06))

    def ice_case(cx,cz,w,d):
        front,back=cz-d/2,cz+d/2
        def surface(z):
            return 1.015+.137*(z-front)/d
        m.box(dark,(cx,.235,cz),(w-.26,.25,d-.17))
        m.box(post,(cx,.615,cz),(w-.095,.59,d-.085))
        for z in (front,back):
            for j in range(3):
                m.box(fir,(cx,.408+.178*j,z),(w,.155,.066))
            for j in range(5):
                m.box(post,(cx-w/2+.065+j*(w-.13)/4,.625,z),(.099,.62,.090))
            m.box(steel,(cx,surface(z)-.018,z),(w+.11,.126,.112))
            m.box(fir,(cx,surface(z)-.14,z),(w+.09,.15,.126))
        for side in (-1,1):
            x=cx+side*w/2
            edge(post,(x,surface(front)-.10,front),(x,surface(back)-.10,back),.101,.20)
            edge(steel,(x,surface(front)-.001,front),(x,surface(back)-.001,back),.115,.11)
        # A continuous faceted bed supports the catch. Chips break the line of its rim.
        grid=[]
        nx,nz=round(w/.26),5
        for j in range(nz+1):
            line=[]
            for i in range(nx+1):
                x=cx-w/2+.037+(w-.074)*i/nx
                z=front+.037+(d-.074)*j/nz
                if 0<i<nx and 0<j<nz:
                    x+=rng.uniform(-.041,.041)
                    z+=rng.uniform(-.040,.040)
                line.append((x,surface(z)+rng.uniform(-.010,.023),z))
            grid.append(line)
        for lo,hi in zip(grid,grid[1:]):
            for i in range(nx):
                m.tri(rng.choice(ice),lo[i],hi[i],hi[i+1])
                m.tri(rng.choice(ice),lo[i],hi[i+1],lo[i+1])
        for i in range(round(11*w)):
            x,z=cx+rng.uniform(-w/2+.086,w/2-.086),cz+rng.uniform(-d/2+.083,d/2-.083)
            y=surface(z)+.014
            r=rng.uniform(.031,.071)
            pts=[(x+r*cos(a),y,z+r*.74*sin(a)) for a in (0,1.79,3.29,4.88)]
            crown=(x+.12*r,y+r*.60,z-.11*r)
            for j in range(4):
                m.tri(ice[(i+j)%3],pts[j],crown,pts[(j+1)%4])
        return surface

    def price_card(text,x,z,y):
        m.box(cream,(x,y,z),(.89,.186,.025))
        m.sign(text,(x,y,z-.017),.76,.113,color="#274f60")
    west,east=-4.47,4.47
    front_z=-3.68
    left_ice=ice_case(west,front_z,3.71,1.37)
    right_ice=ice_case(east,front_z,3.71,1.37)
    inner_ice=ice_case(4.53,-.62,2.91,1.09)
    for label,x in (("ALBACORE",3.55),("ROCKFISH",5.38),("DUNGENESS",-3.55),("OYSTERS",-5.39)):
        price_card(label,x,-4.417,.815)
    price_card("KING SALMON",4.54,-1.207,.822)

    def whole_fish(cx,cz,water,length,yaw,rock=False):
        a=radians(yaw)
        ca,sa=cos(a),sin(a)
        y=water(cz)+.042*length
        def plan(u,v):
            return cx+length*(u*ca-v*sa),cz+length*(u*sa+v*ca)
        def point(u,v,h):
            x,z=plan(u,v)
            return x,y+h*length,z
        def fin(material,uv,lo,hi):
            m.prism(material,[plan(u,v) for u,v in uv],y+lo*length,y+hi*length)
        back=coral if rock else fish_blue
        flank=flesh if rock else silver
        stations=((-.324,.038,.027),(-.190,.106,.065),(.017,.165,.097),
                  (.214,.146,.086),(.350,.087,.063),(.452,.014,.013))
        rings=[[point(u,w*cos(tau*j/8),h*sin(tau*j/8)) for j in range(8)] for u,w,h in stations]
        for lo,hi in zip(rings,rings[1:]):
            for j in range(8):
                k=(j+1)%8
                mat=back if j in (0,7) else belly if j in (3,4) else flank
                m.quad(mat,lo[j],hi[j],hi[k],lo[k])
        for start,row,sgn in ((stations[0][0],rings[0],1),(stations[-1][0],rings[-1],-1)):
            center=point(start,0,0)
            for j in range(8):
                m.tri(flank,center,row[j],row[(j+sgn)%8])
        fin(back,[(-.29,.033),(-.58,.204),(-.50,.047),(-.467,.002),
                  (-.56,-.193),(-.30,-.032)],-.009,.021)
        if rock:
            fin(coral,[(-.16,.091),(-.18,.191),(-.13,.159),(-.103,.228),(-.064,.182),
                       (-.024,.250),(.020,.190),(.070,.267),(.132,.151),(.18,.140)],-.012,.020)
        else:
            fin(back,[(-.064,.144),(-.139,.311),(.092,.149)],-.012,.024)
            for k in range(3):
                u=-.13-.053*k
                v=.104-.020*k
                fin(butter,[(u+.028,v),(u-.045,v+.052),(u-.019,v-.012)],-.006,.015)
        # An outlined pectoral fin and a dark eye on the exposed upper flank.
        fin(back,[(.16,.043),(.225,.019),(.169,-.027),(-.006,-.087)],.068,.085)
        ex,ez=plan(.320,.022)
        m.cyl(butter,(ex,y+length*.073,ez),length*.026,length*.014,9)
        m.cyl(dark,(ex,y+length*.082,ez),length*.014,length*.010,9)
        edge(belly,point(.264,.085,.049),point(.225,.02,.081),.011*length)
        edge(belly,point(.225,.02,.081),point(.231,-.059,.063),.011*length)

    for x,zoff,length,angle in ((3.62,-.43,1.05,9),(3.63,-.03,1.11,-12),(3.65,.39,.96,13)):
        whole_fish(x,front_z+zoff,right_ice,length,angle)
    for x,zoff,length,angle in ((5.30,-.38,.85,-9),(5.42,-.01,.89,16),(5.33,.40,.83,-13)):
        whole_fish(x,front_z+zoff,right_ice,length,angle,True)

    def crab(cx,cz,r,angle):
        ca,sa=cos(angle),sin(angle)
        y=left_ice(cz)+.032
        def p(u,v,h=0):
            return cx+r*(u*ca-v*sa),y+r*h,cz+r*(u*sa+v*ca)
        contour=[(-.57,-.14),(-.42,-.42),(-.16,-.51),(.14,-.49),(.43,-.36),
                 (.58,-.12),(.56,.13),(.36,.32),(.13,.37),(-.14,.38),(-.42,.28)]
        # The ring runs counter-clockwise in plan, giving the domed carapace an upward crown.
        bottom=[p(u,v,-.035) for u,v in contour]
        ring=[p(u,v,.07) for u,v in contour]
        crown=p(.025,-.03,.30)
        for i in range(len(ring)):
            m.quad(coral,bottom[i-1],ring[i-1],ring[i],bottom[i])
            m.tri(copper,ring[i-1],crown,ring[i])
        for side in (-1,1):
            for k in range(3):
                v=-.33+.18*k
                edge(copper,p(side*.40,v,.09),p(side*(.76+.065*k),v-.19,.11),r*.079)
                edge(coral,p(side*(.76+.065*k),v-.19,.11),p(side*(.91+.07*k),v-.38,-.015),r*.057)
            edge(copper,p(side*.39,.18,.11),p(side*.73,.39,.15),r*.12)
            claw=[p(side*u,v) for u,v in ((.67,.33),(.89,.49),(.85,.68),(.78,.55),
                                                    (.66,.70),(.66,.53),(.60,.44))]
            m.prism(coral,[(x,z) for x,_,z in claw],y+.027*r,y+.159*r)
    for dx,dz,r,a in ((-.37,-.29,.36,.33),(.35,-.34,.34,-.27),(-.31,.31,.32,-.54),(.40,.27,.39,.20)):
        crab(-3.52+dx,front_z+dz,r,a)

    def oyster(x,z,a):
        y=left_ice(z)+.035
        r=rng.uniform(.095,.135)
        axis=(cos(a),sin(a))
        def p(u,v,h=0):
            return x+r*(u*axis[0]-v*axis[1]),y+r*h,z+r*(u*axis[1]+v*axis[0])
        ring=[p((.92+.10*cos(3*t))*cos(t),(.66+.19*cos(t))*sin(t),.13+.055*cos(4*t))
              for t in (tau*i/8 for i in range(8))]
        crown=p(-.14,0,.41)
        for i in range(8):
            m.tri(shell if i%3 else belly,ring[i-1],crown,ring[i])
    for row in range(4):
        for col in range(5):
            oyster(-6.03+col*.302+(row%2)*.051,front_z-.43+row*.276,rng.uniform(-pi,pi))

    def fillet(x,z,a,scale):
        y=inner_ice(z)+.032
        ca,sa=cos(a),sin(a)
        def p(u,v,h):
            return x+scale*(u*ca-v*sa),y+scale*h,z+scale*(u*sa+v*ca)
        contour=[(-.54,-.055),(-.32,-.146),(.10,-.192),(.42,-.137),(.49,.016),
                 (.38,.151),(-.09,.157),(-.41,.078)]
        ring=[p(u,v,.090-.045*abs(u)) for u,v in contour]
        crown=p(.07,-.005,.117)
        for i in range(len(ring)):
            j=i-1
            m.quad(silver,p(*contour[j],0),ring[j],ring[i],p(*contour[i],0))
            m.tri(flesh,ring[j],crown,ring[i])
        for u in (-.22,-.027,.16):
            for sign in (-1,1):
                edge(belly,p(u,0,.119-.020*abs(u)),p(u-.095,sign*.096,.095),.016*scale)
    for xx in (3.75,4.62,5.36):
        for dz,theta in ((-.23,.16),(.23,-.27)):
            fillet(xx,-.62+dz,theta,.75)

    # Warm lamps hang below the timber work. The low shades mark the sales counters.
    for x,z,top,bottom in ((-4.54,-3.30,3.95,2.44),(4.54,-3.30,3.95,2.44),
                           (4.40,-.47,3.95,2.72),(-4.54,2.74,3.95,2.72),
                           (0,-1.34,6.27,3.32),(0,1.55,6.27,3.32)):
        edge(dark,(x,top,z),(x,bottom+.17,z),.029)
        m.cyl(navy,(x,bottom+.10,z),.236,.21,18,top_radius=.081)
        m.cyl(cream,(x,bottom-.006,z),.245,.037,18)
        m.cyl(opal,(x,bottom-.034,z),.19,.033,18,top_radius=.211)
