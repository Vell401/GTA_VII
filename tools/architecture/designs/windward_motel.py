"""Windward Motor Court, an eighteen-key California roadside motel."""

from math import atan2, cos, degrees, hypot, pi, sin, sqrt, tau


TITLE = "Мотель Windward"
CATEGORY = "Жильё"


def build(m):
    stucco = m.mat("Windward oyster stucco", "#efe1c4", .85, finish="plaster")
    peach = m.mat("Coral sand plaster", "#d9a286", .82, finish="plaster")
    sand = m.mat("Buff terrazzo", "#d7c7aa", .76, finish="concrete")
    block = m.mat("Cast breeze block", "#f0d7ac", .77, finish="concrete")
    brick = m.mat("Office raked brick", "#ae7859", .86, finish="brick")
    road = m.mat("Private asphalt court", "#746f66", .94, finish="concrete")
    roof = m.mat("Mineral cap sheet", "#a9a69a", .89, finish="concrete")
    white = m.mat("Ivory baked enamel", "#f4e7ca", .42, .16)
    dark = m.mat("Deep petrol enamel", "#255250", .43, .22)
    sea = m.mat("Lagoon enamel", "#62a69a", .43, .24)
    wood = m.mat("Oiled redwood", "#a06c45", .67, finish="wood")
    nickel = m.mat("Brushed aluminium", "#b9c4ba", .31, .68)
    iron = m.mat("Shadow bronze", "#384546", .49, .49)
    glass = m.mat("Pacific picture glass", "#557d80", .21, .29)
    curtain = m.mat("Drawn room curtains", "#c5baa4", .74)
    clear = m.mat("Office plate glass", "#9dccc5", .15, .06, alpha=.19)
    orange = m.mat("Persimmon enamel", "#d66c4e", .46, .10)
    yellow = m.mat("Marigold enamel", "#edb64e", .46, .10)
    opal = m.mat("Honey opal lamps", "#ffe4a0", .30, emission=.48)
    neon = m.mat("Tangerine neon", "#ff8c56", .25, emission=.85)
    tile = m.mat("Sea blue pool ceramic", "#529ca5", .38)
    liner = m.mat("Lagoon pool plaster", "#87cbc6", .48)
    water = m.mat("Windward pool water", "#64cdd2", .13, .14, alpha=.47)
    canvas = m.mat("Sunshade cream canvas", "#f2ddae", .88)

    def rect(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    # Each facade has a tangent along its width and a depth measured into the rooms.
    def at(f, u, y, d):
        x, z, tx, tz = f
        return x + u*tx - d*tz, y, z + u*tz + d*tx

    def panel(f, mat, u0, u1, y0, y1, d0, d1):
        m.box(mat, at(f, (u0+u1)/2, (y0+y1)/2, (d0+d1)/2),
              (u1-u0, y1-y0, d1-d0), -degrees(atan2(f[3], f[2])))

    def pane(f, mat, u0, u1, y0, y1, d):
        m.quad(mat, at(f,u0,y0,d), at(f,u0,y1,d), at(f,u1,y1,d), at(f,u1,y0,d))

    def wall(f, width, bottom, top, holes, mat=stucco):
        edge = 0
        for u, v, sill, head in holes:
            if u > edge:
                panel(f, mat, edge, u, bottom, top, 0, .28)
            if sill > bottom:
                panel(f, mat, u, v, bottom, sill, 0, .28)
            if head < top:
                panel(f, mat, u, v, head, top, 0, .28)
            edge = v
        if edge < width:
            panel(f, mat, edge, width, bottom, top, 0, .28)

    def window(f, u, v, sill, head, handed=1, drape=True):
        panel(f, iron, u, v, sill, head, .19, .27)
        pane(f, glass, u+.055, v-.055, sill+.060, head-.055, .185)
        split = u + (v-u)*(.34 if handed == 1 else .66)
        if drape:
            a, b = (u+.065, split-.048) if handed == 1 else (split+.048, v-.065)
            pane(f, curtain, a, b, sill+.080, head-.077, .171)
            for k in (1, 2, 3):
                x = a+(b-a)*k/4
                pane(f, sand, x, x+.021, sill+.09, head-.08, .166)
        panel(f, nickel, split-.024, split+.024, sill+.05, head-.05, .132, .19)
        panel(f, white, u-.074, v+.074, sill-.065, sill+.012, -.102, .25)

    glyphs = ("abcedf", "bc", "abged", "abgcd", "fgbc",
              "afgcd", "afgecd", "abc", "abcdefg", "abfgcd")
    strokes = {"a": (0,.107,.067,.12), "b": (.054,.061,.067,.114),
               "c": (.054,.008,.067,.059), "d": (0,0,.067,.013),
               "e": (0,.008,.013,.059), "f": (0,.061,.013,.114),
               "g": (.005,.054,.062,.067)}

    def guest(f, width, y, ceiling, floor, index):
        door0, door1 = .30, 1.38
        win0, win1 = 1.86, width-.25
        head = y+2.28
        wall(f, width, y, ceiling, [(door0,door1,y,head), (win0,win1,y+.86,head)])
        panel(f, iron, door0, door1, y+.01, head, .19, .29)
        paint = (yellow, orange, yellow, sea)[(index + 2*floor) % 4]
        panel(f, paint, door0+.053, door1-.053, y+.03, head-.06, .146, .20)
        pane(f, iron, door0+.16, door0+.40, y+1.24, y+2.04, .142)
        pane(f, glass, door0+.19, door0+.37, y+1.28, y+2.00, .140)
        panel(f, nickel, door1-.22, door1-.152, y+.89, y+1.08, .112, .152)
        panel(f, nickel, door1-.32, door1-.16, y+.985, y+1.024, .077, .126)
        panel(f, sand, door0-.042, door1+.042, y, y+.032, -.075, .19)
        window(f, win0, win1, y+.86, head, -1 if index % 3 == 0 else 1)
        tag = 1.61
        panel(f, dark, tag-.133, tag+.133, y+1.51, y+1.72, -.045, .008)
        for digit, number in enumerate((floor+1, index+1)):
            right = tag + .085 - digit*.098
            for segment in glyphs[number]:
                a, b, c, d = strokes[segment]
                pane(f, white, right-c, right-a, y+1.557+b, y+1.557+d, -.049)
        panel(f, iron, tag-.085, tag+.085, y+1.97, y+2.28, -.106, .012)
        panel(f, opal, tag-.064, tag+.064, y+2.01, y+2.24, -.149, -.105)

    def outer_bay(f, width, y, ceiling, i):
        u, v = width*.23, width*.76
        sill, head = y+1.19, y+2.25
        wall(f, width, y, ceiling, [(u,v,sill,head)])
        window(f, u, v, sill, head, 1 if i % 2 else -1, drape=i % 3 != 1)
        panel(f, white, u-.16, v+.16, head+.042, head+.14, -.34, .07)
        for x in (u+.08, v-.08):
            m.beam(nickel, at(f,x,head-.11,-.032), at(f,x,head+.044,-.28), .048)

    outside, inside, back, court = 16.50, 9.90, 11.68, 5.48
    west_end, east_end = -8.10, -3.36
    ground, upper, underside = .22, 3.24, 6.21

    def u_plan(outer, inner, south_w, south_e, inner_z, north):
        return [(-outer,south_w), (-inner,south_w), (-inner,inner_z), (inner,inner_z),
                (inner,south_e), (outer,south_e), (outer,north), (-outer,north)]

    floors = u_plan(16.60,7.86,-9.24,-3.78,3.44,11.80)
    m.prism(sand, floors, 0, ground)
    m.prism(white, floors, 3.00, 3.19)
    m.prism(sand, floors, 3.19, upper)
    eaves = u_plan(16.83,7.62,-9.52,-3.82,3.20,11.98)
    m.prism(wood, eaves, underside, 6.285)
    m.prism(sea, eaves, 6.285, 6.405)
    m.prism(white, eaves, 6.405, 6.525)
    m.prism(roof, u_plan(16.77,7.68,-9.46,-3.76,3.26,11.92), 6.525, 6.555)

    def bays(start, end, count):
        dx, dz = end[0]-start[0], end[1]-start[1]
        length = hypot(dx, dz)
        for i in range(count):
            yield (start[0]+dx*i/count, start[1]+dz*i/count, dx/length, dz/length), length/count

    galleries = [((-inside,west_end),(-inside,court),3),
                 ((-inside,court),(inside,court),4), ((inside,court),(inside,east_end),2)]
    outside_walls = [((-outside,back),(-outside,west_end),5),
                     ((outside,east_end),(outside,back),4),
                     ((outside,back),(-outside,back),7)]
    for floor, (y, ceiling) in enumerate(((ground,3.00),(upper,underside))):
        index = 0
        for a,b,count in galleries:
            for f, width in bays(a,b,count):
                guest(f, width, y, ceiling, floor, index)
                index += 1
        for a,b,count in outside_walls:
            for i,(f,width) in enumerate(bays(a,b,count)):
                if f[3] == 0 and i == 1 and floor == 0:
                    u, v = width*.36, width*.36+1.09
                    wall(f,width,y,ceiling,[(u,v,y,y+2.26)],mat=peach)
                    panel(f,iron,u,v,y+.018,y+2.26,.15,.25)
                    panel(f,sea,u+.052,v-.052,y+.045,y+2.21,.119,.16)
                    panel(f,nickel,u+.13,u+.27,y+.99,y+1.045,.060,.13)
                    panel(f,sand,u-.22,v+.22,0,y+.016,-.69,.15)
                else:
                    outer_bay(f,width,y,ceiling,i+floor)
        west = (-outside,west_end,1,0)
        width = outside-inside
        wall(west,width,y,ceiling,[(.62,5.49,y+.75,y+2.40)])
        window(west,.62,5.49,y+.75,y+2.40,-1)
        east = (inside,east_end,1,0)
        if floor:
            wall(east,width,y,ceiling,[(.55,2.38,y+.96,y+2.30)])
            window(east,.55,2.38,y+.96,y+2.30)
            # A glazed-tile sun and two sails cap the lower office roof.
            panel(east,sea,2.84,6.20,y+.48,y+2.57,-.055,.005)
            for j in range(12):
                a, b = tau*j/12, tau*(j+1)/12
                m.tri(yellow, at(east,3.65,y+1.88,-.059),
                      at(east,3.65+.41*cos(b),y+1.88+.41*sin(b),-.059),
                      at(east,3.65+.41*cos(a),y+1.88+.41*sin(a),-.059))
            for mat,outline in ((white,[(3.14,.91),(4.65,2.32),(4.34,.91)]),
                                (orange,[(4.69,.91),(4.86,2.06),(5.87,.91)])):
                m.tri(mat,*(at(east,x,y+h,-.063) for x,h in outline))
        else:
            panel(east,wood,0,width,y,ceiling,0,.26)

    def rail(a, b, base, posts=True):
        for elevation, material, width in ((.22,sea,.045),(.53,white,.049),(.78,white,.049),(1.035,dark,.082)):
            m.beam(material,(a[0],base+elevation,a[1]),(b[0],base+elevation,b[1]),width)
        if posts:
            count = max(1, round(hypot(a[0]-b[0],a[1]-b[1])/1.47))
            for i in range(count+1):
                t = i/count
                x,z = a[0]+t*(b[0]-a[0]), a[1]+t*(b[1]-a[1])
                m.box(sea,(x,base+.52,z),(.066,1.04,.066))

    for a,b in [((-7.96,-9.12),(-7.96,-2.14)), ((-7.96,-.70),(-7.96,3.55)),
                ((-7.96,3.55),(7.96,3.55)), ((7.96,3.55),(7.96,-3.67)),
                ((7.96,-3.67),(9.90,-3.67)), ((-11.31,-9.12),(-7.96,-9.12))]:
        rail(a,b,upper)
    for a,b,count in [((-7.99,-9.07),(-7.99,3.58),3), ((-7.99,3.58),(7.99,3.58),4),
                      ((7.99,3.58),(7.99,-3.55),2)]:
        for i in range(count+1):
            if i == 0 and a != (-7.99,-9.07):
                continue
            t = i/count
            x,z = a[0]+t*(b[0]-a[0]),a[1]+t*(b[1]-a[1])
            for lo,hi in ((ground,3.00),(upper,underside)):
                m.box(dark,(x,(lo+hi)/2,z),(.115,hi-lo,.115))
                m.box(white,(x,hi-.11,z),(.167,.22,.167))

    # Hollow lozenge blocks screen the west porch. Opposing molds pair into chevrons.
    def screen(left, bottom, z, nx, ny):
        w, h, depth = .656, .57, .235
        for col in range(nx):
            for row in range(ny):
                x, y = left+(col+.5)*w, bottom+(row+.5)*h
                lean = pi/4 if (row+col) % 2 else -pi/4
                outer, hole = [], []
                for j in range(8):
                    a = j*tau/8
                    c, s = cos(a), sin(a)
                    r = 1/max(abs(c),abs(s))
                    v = 1/sqrt((cos(a-lean)/1.20)**2+(sin(a-lean)/.57)**2)
                    outer.append((x+c*r*w*.5,y+s*r*h*.5))
                    hole.append((x+c*v*w*.5,y+s*v*h*.5))
                for j in range(8):
                    i = j-1
                    oi,oj = outer[i],outer[j]
                    hi,hj = hole[i],hole[j]
                    m.quad(block,(*oi,z),(*hi,z),(*hj,z),(*oj,z))
                    m.quad(block,(*oj,z+depth),(*hj,z+depth),(*hi,z+depth),(*oi,z+depth))
                    m.quad(block,(*hi,z),(*hi,z+depth),(*hj,z+depth),(*hj,z))
        right, top = left+nx*w, bottom+ny*h
        for x in (left,right):
            rect(block,x-.054,x+.054,bottom-.04,top+.04,z-.016,z+depth+.012)
        for y in (bottom,top):
            rect(white,left-.08,right+.08,y-.055,y+.055,z-.040,z+depth+.028)

    for base in (ground,upper):
        rect(peach,-16.39,-11.33,base,base+.24,-9.15,-8.92)
        screen(-16.16,base+.24,-9.14,7,4)

    # The stair rises beside the west gallery to an opening in the upper guard.
    x0, x1, z0, z1 = -7.87,-6.57,-7.76,-2.12
    base = .119
    for i in range(18):
        z = z0+(z1-z0)*i/18
        top = base+(upper-base)*(i+1)/18
        rect(sand,x0,x1,top-.106,top,z-.021,z+(z1-z0)/18+.010)
    rect(sand,x0-.08,x1,upper-.18,upper,z1,-.70)
    for x in (x0+.055,x1-.055):
        m.beam(dark,(x,base+.025,z0),(x,upper-.19,z1),.115,.20)
        for rise in (.55,1.00):
            m.beam(nickel,(x,base+rise+.12,z0),(x,upper+rise,z1),.050)
        for i in range(5):
            t=i/4
            m.box(sea,(x,base+(upper-base)*t+.54,z0+(z1-z0)*t),(.055,1.05,.055))
    rail((x1-.055,z1),(x1-.055,-.76),upper)
    rail((x1-.055,-.76),(x0-.05,-.76),upper)

    # The pool terrace is raised above the parking court. Its actual basin and
    # four submerged steps fit inside the model above the catalog ground plane.
    dx0,dx1,dz0,dz1 = -6.31,1.08,-7.74,2.47
    cx,cz,rx,rz = -2.63,-2.38,2.59,4.12
    deck_y = 1.15
    rect(road,-7.86,7.86,0,.117,dz1,3.44)
    rect(road,-7.86,dx0,0,.117,dz0,dz1)
    rect(road,dx1,7.86,0,.117,dz0,dz1)
    apron=[(-16.58,-10.61),(-15.53,-12.26),(15.55,-12.26),(16.57,-11.42),
           (16.57,dz0),(-16.58,dz0)]
    m.prism(road,apron,0,.117)
    rect(road,7.86,9.91,0,.117,dz0,-3.68)
    angles = sorted([tau*i/36 for i in range(36)] +
                    [atan2((z-cz)/rz,(x-cx)/rx)%tau for x in (dx0,dx1) for z in (dz0,dz1)])
    basin, coping, edge = [],[],[]
    for a in angles:
        c,s = cos(a),sin(a)
        r = 1+.08*s-.38*max(0,c)**12
        vx,vz=rx*c,rz*s
        basin.append((cx+vx*r,cz+vz*r))
        coping.append((cx+(rx+.19)*c*r,cz+(rz+.19)*s*r))
        reach = min(((dx1 if vx>0 else dx0)-cx)/vx if abs(vx)>1e-8 else 1e5,
                    ((dz1 if vz>0 else dz0)-cz)/vz if abs(vz)>1e-8 else 1e5)
        edge.append((cx+vx*reach,cz+vz*reach))

    def level(p,y):
        return p[0],y,p[1]

    for j in range(len(basin)):
        i=j-1
        ai,aj=basin[i],basin[j]
        bi,bj=coping[i],coping[j]
        ei,ej=edge[i],edge[j]
        m.quad(sand,level(ei,deck_y),level(bi,deck_y),level(bj,deck_y),level(ej,deck_y))
        m.quad(white,level(bi,1.185),level(ai,1.185),level(aj,1.185),level(bj,1.185))
        m.quad(white,level(bi,deck_y),level(bi,1.185),level(bj,1.185),level(bj,deck_y))
        for low,high,material in ((.038,.89,liner),(.89,1.08,tile),(1.08,1.185,white)):
            m.quad(material,level(ai,low),level(aj,low),level(aj,high),level(ai,high))
        m.quad(peach,level(ei,0),level(ei,deck_y),level(ej,deck_y),level(ej,0))
        m.tri(liner,(cx,.038,cz),level(aj,.038),level(ai,.038))
        m.tri(water,(cx,.990,cz),level(aj,.990),level(ai,.990))
    for x0,x1,z0,z1 in [(dx0,dx1,dz0-.025,dz0+.025),(dx0,dx1,dz1-.025,dz1+.025),
                          (dx0-.025,dx0+.025,dz0,dz1),(dx1-.025,dx1+.025,dz0,dz1)]:
        rect(tile,x0,x1,.84,.96,z0,z1)

    bottom = .038
    for limit,top in ((-4.61,.255),(-4.99,.45),(-5.37,.64),(-5.74,.83)):
        step=[]
        ends=[]
        for j,q in enumerate(basin):
            p=basin[j-1]
            if (p[1] < limit) != (q[1] < limit):
                x=p[0]+(q[0]-p[0])*(limit-p[1])/(q[1]-p[1])
                step.append((x,limit))
                ends.append(x)
            if q[1] < limit:
                step.append(q)
        m.prism(liner,step,bottom,top)
        rect(tile,min(ends)+.045,max(ends)-.045,top-.015,top+.006,limit-.061,limit+.003)
        bottom=top
    for i in range(6):
        height=.117+(deck_y-.117)*(i+1)/6
        rect(sand,-2.02,-.64,.117,height,dz0-(6-i)*.30,dz0-(5-i)*.30)
    for x in (-2.05,-.61):
        m.beam(nickel,(x,1.04,dz0-1.77),(x,2.06,dz0),.059)
        for z,y in ((dz0-1.65,.28),(dz0-.12,1.07)):
            m.box(nickel,(x,y+.42,z),(.060,.84,.060))
    for x in (-3.38,-2.52):
        path=[(x,deck_y,-6.95),(x,1.77,-6.95),(x,1.86,-6.83),(x,1.82,-6.61),
              (x,1.20,-5.58),(x,.645,-5.49)]
        for p,q in zip(path,path[1:]):
            m.beam(nickel,p,q,.057)

    # Two webbed sunbeds and a scalloped parasol sit on the motel's terrace.
    def cot(x,z,flip):
        def place(s,y,t):
            return x+s,deck_y+y,z+flip*t
        for s in (-.32,.32):
            for a,b in (((s,.04,-.73),(s,.31,-.60)),((s,.31,.60),(s,.04,.74)),
                        ((s,.31,-.84),(s,.31,.23)),((s,.31,.23),(s,.76,.84))):
                m.beam(nickel,place(*a),place(*b),.043)
        for k in range(9):
            t=-.77+k*.185
            y=.328+max(0,t-.23)*.74
            t1=t+.151
            h=.328+max(0,t1-.23)*.74
            m.beam(canvas if k%3 else sea,place(0,y,t),place(0,h,t1),.595,.026)
    cot(-5.65,-.04,1)
    cot(.46,.13,-1)
    px,pz=-5.14,1.48
    m.cyl(sand,(px,deck_y+.045,pz),.27,.09,14)
    m.cyl(nickel,(px,deck_y+1.13,pz),.035,2.18,10)
    crown=(px,deck_y+2.52,pz)
    for i in range(10):
        a,b=i*tau/10,(i+1)*tau/10
        mid=(a+b)/2
        p=(px+1.14*cos(a),deck_y+2.03,pz+1.14*sin(a))
        q=(px+1.14*cos(b),deck_y+2.03,pz+1.14*sin(b))
        tip=(px+1.18*cos(mid),deck_y+1.98,pz+1.18*sin(mid))
        dip=(tip[0],tip[1]-.12,tip[2])
        fabric=canvas if i%2 else orange
        m.tri(fabric,crown,tip,p)
        m.tri(fabric,crown,q,tip)
        soffit=(px,crown[1]-.015,pz)
        m.tri(fabric,soffit,p,tip)
        m.tri(fabric,soffit,tip,q)
        m.tri(fabric,p,tip,dip)
        m.tri(fabric,tip,q,dip)
        m.beam(nickel,(px,deck_y+2.41,pz),(p[0],p[1]-.026,p[2]),.019)
    m.cyl(white,(px,deck_y+2.56,pz),.043,.089,10,.020)
    for x in (1.60,4.40,7.20):
        rect(white,x-.043,x+.043,.117,.123,-1.95,2.87)
    for x in (3.00,5.80):
        rect(sand,x-.89,x+.89,.117,.255,2.33,2.58)
        for off in (-.61,.61):
            rect(yellow,x+off-.12,x+off+.12,.255,.261,2.35,2.56)

    # Reception wraps the short east wing, with a folded drive-up canopy and
    # a real glazed front, front desk, key rack and banquette behind the glass.
    rect(sand,9.83,16.58,0,ground,-9.54,-3.36)
    rect(sand,8.94,16.68,.117,ground,-10.30,-9.54)
    rect(wood,9.80,16.62,2.98,3.065,-9.62,-3.38)
    rect(white,9.75,16.70,3.065,3.20,-9.68,-3.40)
    rect(roof,9.82,16.63,3.20,3.226,-9.59,-3.43)
    front=(9.90,-9.24,1,0)
    side=(16.50,-9.24,0,1)
    inside_f=(9.90,-3.36,0,-1)
    panel(inside_f,brick,0,5.88,ground,2.98,0,.24)
    panel(side,brick,3.65,5.88,ground,2.98,0,.24)
    for f, spans in ((front,[(0,1.06,0),(1.06,2.32,.32),(2.32,4.68,0),(4.68,6.60,0)]),
                     (side,[(0,1.80,0),(1.80,3.65,0)])):
        for u,v,offset in spans:
            pane(f,clear,u+.037,v-.037,ground+.075,2.93,offset+.09)
            for h in (ground+.075,2.46,2.95):
                panel(f,iron,u,v,h-.035,h+.035,offset+.025,offset+.14)
            panel(f,nickel,u-.038,u+.038,ground,2.98,offset-.008,offset+.15)
            if offset:
                for x in (u,v):
                    panel(f,wood,x-.048,x+.048,ground,2.98,0,offset+.14)
                panel(f,nickel,v-.18,v-.14,1.02,1.48,offset+.009,offset+.082)
    rect(wood,12.41,15.78,ground,1.20,-6.19,-5.41)
    rect(sand,12.29,15.88,1.20,1.30,-6.27,-5.32)
    rect(wood,12.43,15.31,1.35,2.40,-3.65,-3.35)
    rect(iron,12.50,15.24,1.42,2.33,-3.677,-3.64)
    for row in range(3):
        for col in range(8):
            x,h=12.62+.344*col,1.55+.265*row
            rect(wood,x,x+.244,h,h+.158,-3.699,-3.676)
            rect(yellow,x+.100,x+.149,h+.043,h+.11,-3.720,-3.697)
    rect(wood,10.18,10.55,ground,.61,-7.96,-5.86)
    rect(orange,10.10,10.67,.61,.72,-8.01,-5.82)
    rect(orange,10.05,10.18,.72,1.17,-8.01,-5.82)
    rect(dark,12.15,15.96,2.47,2.91,-9.34,-9.20)
    m.sign("OFFICE",(14.055,2.69,-9.348),2.20,.32,color="#fff0cb")
    sections=[((4.04,3.97,-10.85),(5.62,3.65,-7.74)),
              ((9.78,3.25,-11.84),(10.53,3.22,-7.08)),
              ((16.97,4.38,-11.65),(16.91,3.56,-7.60))]

    def lift(p, h):
        return p[0],p[1]+h,p[2]

    for (a,b),(c,d) in zip(sections,sections[1:]):
        m.tri(sea,a,b,c)
        m.tri(sea,c,b,d)
        for vertices in ((a,c,b),(c,d,b)):
            m.tri(wood,*(lift(p,-.185) for p in vertices))
    rim=[s[0] for s in sections]+[s[1] for s in reversed(sections)]
    for i,p in enumerate(rim):
        q=rim[i-1]
        m.quad(white,q,p,lift(p,-.185),lift(q,-.185))
        m.beam(nickel,p,q,.049)
    for a,b in [((5.65,.117,-9.81),(5.02,3.63,-10.12)),((5.65,.117,-9.81),(6.67,3.41,-8.84)),
                ((15.64,ground,-10.08),(16.10,3.76,-10.36))]:
        m.beam(dark,a,b,.141,.161)
    for x in (11.54,14.18):
        m.cyl(iron,(x,2.77,-6.88),.020,.41,8)
        m.cyl(opal,(x,2.48,-6.88),.19,.16,14,.082)

    # The blade, separate letter cabinets and compass star are legible against
    # the sky above the west wing from the normal street approach.
    sx,sz=-12.44,-10.83
    def blade(mat, outline, front_z, rear_z):
        m.profile(mat,[(sx+x,y) for x,y in outline],sz+front_z,sz+rear_z)

    rect(sand,sx-.98,sx+1.04,.117,.41,sz-.48,sz+.48)
    blade(white,[(-.74,.41),(-.28,.41),(1.55,9.62),(1.37,10.02)],-.16,.18)
    blade(orange,[(.40,.41),(.83,.41),(-.94,9.00),(-1.37,9.38)],-.13,.15)
    silhouette=[(-3.43,7.11),(-2.87,8.85),(3.36,9.08),(2.69,7.44),(-2.12,6.87)]
    blade(nickel,silhouette,-.25,.25)
    face=[(-3.32,7.16),(-2.80,8.77),(3.23,8.99),(2.61,7.52),(-2.10,6.95)]
    for fz in (-.290,.25):
        blade(dark,face,fz,fz+.04)
    for offset,yaw in ((-.298,0),(.299,180)):
        m.sign("WINDWARD",(sx,8.085,sz+offset),5.31,.86,yaw,color="#fff0c8")
    for a,b in zip(face[:2],face[1:3]):
        m.beam(neon,(sx+a[0],a[1]-.035,sz-.313),(sx+b[0],b[1]-.035,sz-.313),.043)
    blade(white,[(-1.90,6.82),(2.10,7.18),(1.85,6.17),(-2.19,5.91)],-.21,.19)
    m.sign("M O T E L",(sx-.08,6.54,sz-.22),3.42,.51,color="#395b57")
    rect(dark,sx-1.37,sx+1.24,4.83,5.53,sz-.24,sz+.22)
    m.sign("VACANCY",(sx-.065,5.18,sz-.252),2.05,.32,color="#ffa17b")
    starx,stary=sx+1.41,9.77
    star=[]
    for i in range(16):
        a=tau*i/16
        r=(.89 if i%4==0 else .49) if i%2==0 else .12
        star.append((starx+r*cos(a),stary+r*sin(a)))
    m.profile(yellow,star,sz-.235,sz-.161)
    m.profile(opal,[(starx-.114,stary),(starx,stary+.17),
                    (starx+.114,stary),(starx,stary-.17)],sz-.255,sz-.232)

    # Curbs, louvered package units, roof upstands and rainwater leaders.
    for a,b in [((-16.41,-8.11),(-16.41,11.62)),((-16.41,11.60),(16.40,11.60)),
                ((16.41,11.60),(16.41,-3.32))]:
        m.beam(stucco,(a[0],6.69,a[1]),(b[0],6.69,b[1]),.18,.28)
        m.beam(nickel,(a[0],6.839,a[1]),(b[0],6.839,b[1]),.221,.052)
    for x,z in [(-13.51,-1.62),(-6.60,8.57),(9.24,8.32)]:
        rect(iron,x-1.04,x+1.04,6.555,6.72,z-.64,z+.64)
        rect(sand,x-1.12,x+1.12,6.72,7.38,z-.71,z+.71)
        rect(nickel,x-1.16,x+1.16,7.38,7.445,z-.75,z+.75)
        rect(iron,x-.90,x+.88,6.79,7.29,z-.721,z-.710)
        for h in (6.86,6.99,7.12,7.25):
            rect(nickel,x-.84,x+.82,h,h+.034,z-.75,z-.72)
        m.cyl(iron,(x+.40,7.47,z),.405,.051,16)
        m.cyl(nickel,(x+.40,7.51,z),.078,.041,12)
        for a in (0,45,90,135):
            m.box(nickel,(x+.40,7.504,z),(.736,.025,.032),a)
    for x,z in [(-13.93,-5.33),(2.40,9.74),(13.77,.35)]:
        m.cyl(iron,(x,6.59,z),.21,.067,12)
        m.cyl(nickel,(x,6.85,z),.108,.47,12)
        m.cyl(iron,(x,7.11,z),.207,.11,12,.092)
    for x,z in [(-16.55,-3.09),(16.55,3.92),(-10.35,11.75),(5.24,11.75)]:
        m.cyl(sea,(x,3.32,z),.063,6.39,10)
