"""Canal Gardens, twenty flats on the port's old towpath."""

from math import ceil, cos, dist, pi, sin


TITLE = "Галерейный дом Canal Gardens"
CATEGORY = "Жильё"


def build(m):
    wall = m.mat("Canal pale precast panels", "#d5d4cb", .88, finish="concrete")
    edge = m.mat("Limewashed slab ends", "#e7e3d6", .82, finish="concrete")
    paving = m.mat("Salt grey broom finish", "#aaa9a1", .91, finish="concrete")
    joint = m.mat("Shadow joint", "#6f7976", .87)
    blue = m.mat("Canal blue stair paint", "#417071", .79, finish="concrete")
    rail = m.mat("Faded petrol steel", "#395253", .53, .32)
    iron = m.mat("Blackened folded steel", "#303d41", .58, .36)
    alloy = m.mat("Dull aluminium", "#abb2a9", .39, .52)
    mustard = m.mat("Faded taxi yellow", "#e8ba56", .62, .08)
    ochre = m.mat("Old maize door paint", "#c89b48", .66, .05)
    chalk = m.mat("Chalk white enamel", "#f4edd9", .51, .12)
    lamp = m.mat("Warm porch diffuser", "#ffe4ac", .31, emission=.48)
    glass = m.mat("Blue grey sash glass", "#537179", .19, .23)
    sky = m.mat("Upper pane reflection", "#829ca2", .23, .19)
    shade = m.mat("Drawn kitchen shade", "#c4bdab", .79)
    cloth = m.mat("Sun bleached cotton", "#e6dac0", .94, double_sided=True)
    coral = m.mat("Poppy bath towel", "#c5674c", .91, double_sided=True)
    canvas = m.mat("Ochre shade canvas", "#c59b56", .86, double_sided=True)
    clay = m.mat("Clay planter", "#ae6546", .86)
    soil = m.mat("Potting earth", "#59493b", .98)
    sage = m.mat("Sage agave", "#779264", .79, double_sided=True)
    leaf = m.mat("Dark agave", "#4c6c51", .82, double_sided=True)
    matting = m.mat("Coir doormat", "#916c4e", .95)

    left, right = -13.25, 13.25
    front, back, walk = -1.32, 6.03, -3.25
    ground, height = .065, 3.06
    roof = ground + 4*height
    bays = (-10.6, -5.3, 0, 5.3, 10.6)
    hands = (1,-1,1,1,-1)

    def rect(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    # Facade coordinates run along the wall and into each reveal.
    street = (0, front, 1, 0)
    yard = (0, back, -1, 0)

    def point(f, u, y, d):
        x, z, tx, tz = f
        return x + u*tx - d*tz, y, z + u*tz + d*tx

    def pane(f, mat, a, b, lo, hi, d):
        m.quad(mat, point(f,a,lo,d), point(f,a,hi,d), point(f,b,hi,d), point(f,b,lo,d))

    def trim(f, mat, a, b, lo, hi, face, bed, sides=range(4)):
        # Return only exposed edges of cast-in strips and folded channels.
        ring = ((a,lo), (b,lo), (b,hi), (a,hi))
        pane(f,mat,a,b,lo,hi,face)
        for i in sides:
            p, q = ring[i-1], ring[i]
            m.quad(mat, point(f,*p,face), point(f,*q,face), point(f,*q,bed), point(f,*p,bed))

    def precast(f, a, b, y, holes):
        limit = y+height-.215
        last = a
        for u,w,sill,head in holes:
            l,r = u-w/2,u+w/2
            lo,hi = y+sill,y+head
            pane(f,wall,last,l,y,limit,0)
            if sill:
                pane(f,wall,l,r,y,lo,0)
            pane(f,wall,l,r,hi,limit,0)
            ring = ((l,lo), (r,lo), (r,hi), (l,hi))
            for i, p in enumerate(ring):
                q = ring[i-1]
                m.quad(wall, point(f,*p,0), point(f,*q,0), point(f,*q,.19), point(f,*p,.19))
            pane(f,iron,l,r,lo,hi,.19)
            last = r
        pane(f,wall,last,b,y,limit,0)

    def sash(f, opening, y, key):
        u,w,sill,head = opening
        a,b = u-w/2+.055,u+w/2-.055
        lo,hi = y+sill+.053,y+head-.055
        split = u+w*(.103 if key % 2 else -.103)
        pane(f,glass,a,b,lo,hi,.178)
        if key % 3 != 1:
            l,r = (a,split) if key % 4 < 2 else (split,b)
            drop = (hi-lo)*(.26+.15*(key % 5))
            pane(f,shade if key % 3 else sky,l,r,hi-drop,hi,.166)
            pane(f,alloy,l,r,hi-drop,hi-drop+.031,.158)
        if w > 2:
            pane(f,sky,a,b,hi-.275,hi,.152)
            trim(f,iron,a,b,hi-.302,hi-.256,.092,.17,(1,3))
        trim(f,alloy,split-.027,split+.027,lo,hi,.084,.173,(0,2))
        trim(f,edge,a-.12,b+.12,lo-.105,lo-.033,-.105,.18)

    # A two-digit stencil reuses the same enamel across all twenty doors.
    def unit_number(x, y, level, unit):
        strokes = ((0,.102,.058,.114),(.046,.063,.058,.102),(.046,.012,.058,.051),
                   (0,0,.058,.012),(0,.012,.012,.051),(0,.063,.012,.102),(0,.051,.058,.063))
        digits = ("", "12", "01643", "01623", "5612", "05623")
        for i,n in enumerate((level+1,unit+1)):
            u = x+.07-i*.080
            for c in digits[n]:
                a,lo,b,hi = strokes[int(c)]
                pane(street,iron,u-b,u-a,y+lo,y+hi,.123)

    def entry(opening, y, level, unit, hand):
        x,w,_,head = opening
        key = level*5+unit
        trim(street,ochre if key in (0,4,8,11,17) else mustard,
             x-.478,x+.478,y+.024,y+head-.052,.129,.19)
        trim(street,alloy,x-.55,x+.55,y,y+.026,-.058,.18)
        pane(street,alloy,x-.449,x+.449,y+.046,y+.15,.125)
        unit_number(x,y+1.79,level,unit)
        pane(street,iron,x-.02,x+.02,y+1.515,y+1.555,.123)
        grip = x+.369*hand
        trim(street,alloy,grip-.04,grip+.04,y+.89,y+1.10,.092,.13)
        m.box(iron,(grip-.05*hand,y+.968,front+.066),(.163,.035,.065))
        lamp_x = x+.75*hand
        trim(street,rail,lamp_x-.094,lamp_x+.094,y+1.89,y+2.21,-.073,0)
        trim(street,lamp,lamp_x-.072,lamp_x+.072,y+1.93,y+2.17,-.135,-.073)
        if key % 3 != 1:
            rect(matting if key % 2 else rail,x-.418,x+.418,y,y+.016,front-.54,front-.052)

    def guard(start, finish, grip=rail, bars=4, join_start=False, join_end=False):
        length = dist(start,finish)
        n = ceil(length/1.17)
        def at(t, h):
            x,y,z = (a+(b-a)*t for a,b in zip(start,finish))
            return x,y+h,z
        for i in range(1 if join_start else 0,n if join_end else n+1):
            x,y,z = at(i/n,0)
            # Open-ended square tube, welded to the frame at both ends.
            rim = [(x-.023,z-.023),(x+.023,z-.023),(x+.023,z+.023),(x-.023,z+.023)]
            for j,(x0,z0) in enumerate(rim):
                x1,z1 = rim[j-1]
                m.quad(rail,(x0,y,z0),(x1,y,z1),(x1,y+1.05,z1),(x0,y+1.05,z0))
        for i in range(bars):
            h = .183+i*.85/bars
            m.beam(rail,at(0,h),at(1,h),.032,.029)
        m.beam(grip,at(0,1.058),at(1,1.058),.064,.057)

    def cooler(x, y):
        # A window unit with a folded drip tray and a rear discharge grille.
        rect(alloy,x-.425,x+.425,y-.056,y,back+.015,back+.462)
        rect(edge,x-.38,x+.38,y,y+.376,back-.07,back+.427)
        pane(yard,iron,-x-.33,-x+.33,y+.052,y+.33,-.43)
        for i in range(4):
            h = y+.08+i*.068
            pane(yard,alloy,-x-.33,-x+.33,h,h+.023,-.436)
        for dx in (-.296,.296):
            m.beam(rail,(x+dx,y-.337,back),(x+dx,y-.05,back+.32),.041)

    # Five bays on each floor. Kitchens face the common walk, larger rooms
    # look over the yard. Pairs of flats share the downpipes at their walls.
    rect(paving,left-.12,right+.12,0,ground,walk,back+.11)
    for level in range(4):
        y = ground+level*height
        top = y+height
        rect(paving,left-.075,right+.075,top-.215,top,walk+.095,back+.077)
        rect(edge,left-.095,right+.095,top-.172,top,walk,walk+.096)
        rect(rail,left-.094,right+.094,top-.218,top-.171,walk+.019,walk+.096)
        for unit,c in enumerate(bays):
            hand = hands[unit]
            door = (c-1.63*hand,1.075,0,2.24)
            kitchen = (c+.76*hand,2.12 if unit%2 else 1.94,1.055,2.24)
            precast(street,c-2.65,c+2.65,y,sorted((door,kitchen)))
            entry(door,y,level,unit,hand)
            sash(street,kitchen,y,unit+level*3)

            key = level*5+unit
            french = level and unit in (1,3)
            sitting = (-c-.985*hand,2.54,.088 if french else .648,2.34)
            bedroom = (-c+1.58*hand,1.34,.98,2.34)
            precast(yard,-c-2.65,-c+2.65,y,sorted((sitting,bedroom)))
            sash(yard,sitting,y,key+3)
            sash(yard,bedroom,y,key*3+1)
            x = -sitting[0]
            if french:
                # Shallow Juliet ledges, with side returns into the concrete.
                rect(edge,x-1.44,x+1.44,y-.095,y+.01,back+.07,back+.473)
                guard((x-1.38,y,back+.41),(x+1.38,y,back+.41))
                for dx in (-1.38,1.38):
                    for dh in (.28,.69,1.058):
                        m.beam(rail,(x+dx,y+dh,back),(x+dx,y+dh,back+.41),.043)
            if key in (0,3,7,9,10,13,16,19):
                cooler(-bedroom[0],y+1.015)
        for x in (-7.95,-2.65,2.65,7.95):
            pane(street,joint,x-.013,x+.013,y,top-.215,-.003)
            pane(yard,joint,-x-.014,-x+.014,y,top-.215,-.003)
        for side in (-1,1):
            f = (side*right,0,0,side)
            slots = ((-.088*side,1.21,1.29,2.24),(4.20*side,1.85,.85,2.24))
            precast(f,min(front*side,back*side),max(front*side,back*side),y,sorted(slots))
            for j,opening in enumerate(slots):
                sash(f,opening,y,level*2+j+side)
            trim(f,blue,side*1.95-.52,side*1.95+.52,y,top-.215,-.029,0)
            trim(f,edge,side*4.2-1.1,side*4.2+1.1,y+2.30,y+2.393,-.41,0)
        if level:
            # Leave the full width of the stair entrance open.
            for a,b in ((left+.13,-1.21),(.37,right-.13)):
                guard((a,y,walk+.115),(b,y,walk+.115))
            for x in (left+.13,right-.13):
                guard((x,y,walk+.115),(x,y,front),join_start=True)

    for x in (left+.13,-7.95,-2.65,2.65,7.95,right-.13):
        rect(edge,x-.117,x+.117,ground,roof-.218,walk+.153,walk+.417)
        rect(blue,x-.132,x+.132,ground,ground+.435,walk+.14,walk+.426)
    for x in (-7.95,2.65,7.95):
        rect(alloy,x-.064,x+.064,.24,roof+.21,back+.112,back+.207)
        rect(rail,x-.11,x+.11,roof+.065,roof+.234,back-.19,back+.237)
        for level in range(4):
            y = ground+level*height+.35
            rect(rail,x-.083,x+.083,y,y+.058,back,back+.235)

    # The switchback projects from the long side. A folded concrete slab
    # connects the two landings, with nine 170 mm rises per flight.
    foot, turn = .37,3.07
    tower_z = -6.06
    rise, going = height/18,(turn-foot)/9
    cap = roof+.465
    rect(paving,-1.47,5.19,0,ground,-6.76,walk)
    rect(edge,-1.347,-1.077,ground,cap,tower_z-.097,-5.24)
    rect(edge,-1.347,-1.077,ground,cap,-3.92,walk)
    rect(blue,3.12,5.014,ground,cap+.542,-6.23,-6.014)
    rect(edge,4.774,5.014,ground,cap,-6.014,-5.22)
    rect(edge,4.774,5.014,ground,cap,-3.93,walk)
    rect(edge,.372,.58,ground,cap,-6.22,-6.02)
    rect(edge,-1.492,5.14,cap,cap+.198,-6.347,walk+.18)
    rect(rail,-1.512,5.16,cap+.198,cap+.257,-6.368,walk+.20)
    rect(mustard,3.083,5.051,cap+.542,cap+.623,-6.268,-5.997)

    def stairs(x, y, direction, z0, z1):
        # A bevel softens the transition onto each tread. The underside
        # starts flush with the ground for the street flight only.
        steps = [(x,y)]
        for i in range(9):
            u,h = x+i*direction*going,y+(i+1)*rise
            steps.extend(((u,h-.06),(u+direction*.06,h),(u+direction*going,h)))
            if i in (0,8):
                a,b = sorted((u+direction*.064,u+direction*.112))
                m.quad(mustard,(a,h+.002,z0),(a,h+.002,z1),(b,h+.002,z1),(b,h+.002,z0))
        end = x+direction*9*going
        steps.extend(((end,y+9*rise-.207),(x,max(0,y-.207))))
        m.profile(edge,steps,z0,z1)
        for z in (z0+.058,z1-.058):
            guard((x,y,z),(end,y+9*rise,z),mustard,bars=3)

    for level in range(3):
        y = ground+height*level
        mid, upper = y+height/2,y+height
        stairs(foot,y,1,-6.015,-4.699)
        stairs(turn,mid,-1,-4.635,-3.307)
        rect(paving,turn,4.825,mid-.207,mid,tower_z,walk-.054)
        rect(paving,-1.142,foot,upper-.207,upper,tower_z,walk)
        guard((turn,mid,-3.365),(4.78,mid,-3.365),join_start=True)
        guard((4.708,mid,-5.265),(4.708,mid,-3.89))
        guard((-1.12,upper,-5.957),(foot,upper,-5.957),join_end=level<2)
        guard((-1.015,upper,-5.26),(-1.015,upper,-3.86))
        rect(iron,-.872,.052,upper-.297,upper-.207,-5.77,-5.553)
        rect(lamp,-.832,.012,upper-.318,upper-.297,-5.727,-5.594)
    guard((foot,ground+3*height,-5.957),(foot,ground+3*height,-4.577),
          join_start=True,join_end=True)

    # The stair's address is a two-colour stencil of a sun over a canal.
    # Its blank face doubles as the backing for four rows of letter boxes.
    cx = 4.067
    def badge(x, y):
        return cx+x, y, -6.24
    for i in range(12):
        a,b = i*pi/12,(i+1)*pi/12
        m.tri(mustard,badge(0,11.347),badge(.648*cos(b),11.347+.648*sin(b)),
              badge(.648*cos(a),11.347+.648*sin(a)))
    for row in range(3):
        h = 11.19-row*.209
        w = .724-row*.07
        for a,b,y0,y1 in ((-w,-.14,h,h-.096),(-.14,.20,h-.096,h+.02),(.20,w,h+.02,h-.04)):
            m.quad(chalk,badge(a,y0),badge(b,y1),badge(b,y1-.085),badge(a,y0-.085))
    m.sign("604",(cx,10.02,-6.249),1.462,.768,color="#f7edd1")
    rect(alloy,5.037,5.116,ground+.23,cap,-5.682,-5.597)
    for level in range(4):
        y = ground+height*level+1.35
        rect(rail,5.014,5.127,y,y+.056,-5.697,-5.582)
    rect(rail,-1.49,1.04,2.573,2.871,-6.713,-6.042)
    rect(mustard,-1.52,1.065,2.871,2.936,-6.74,-6.026)
    m.sign("CANAL GARDENS",(-.225,2.722,-6.724),2.236,.211)
    rect(edge,3.022,5.109,2.077,2.187,-6.659,-6.23)
    rect(lamp,3.474,4.664,2.023,2.077,-6.533,-6.343)
    mail = (cx,-6.23,1,0)
    trim(mail,iron,-.888,.888,.742,1.864,-.168,0)
    for row in range(4):
        for col in range(5):
            u,h = (col-2)*.34,.775+row*.264
            trim(mail,alloy if (row,col) not in ((0,1),(2,4)) else edge,
                 u-.163,u+.163,h,h+.25,-.19,-.168)
            pane(mail,iron,u-.126,u+.126,h+.159,h+.189,-.194)
            pane(mail,chalk,u-.116,u+.026,h+.049,h+.108,-.194)
            pane(mail,iron,u+.078,u+.115,h+.056,h+.098,-.195)

    def agave(x, y, z, size, phase):
        for i in range(10):
            angle = i*2.4+phase
            a,b = cos(angle),sin(angle)
            reach = size*(.68-.044*i)
            h = size*(.44+.055*i)
            def at(rise, run, side=0):
                return (x+run*reach*a-side*size*b,y+rise*h,z+run*reach*b+side*size*a)
            root,tip = at(0,.01),at(1,1)
            mid = at(.68,.47)
            for sign in (-1,1):
                fold = at(.53,.49,.088*sign)
                mat = leaf if sign == -1 or i%3 == 2 else sage
                m.tri(mat,root,mid,fold)
                m.tri(mat,fold,mid,tip)

    # Keep a clear strip along the gallery between the garden and the rail.
    rect(paving,.698,2.904,ground,.445,-6.686,-6.012)
    rect(edge,.662,2.94,.445,.501,-6.719,-5.997)
    rect(soil,.736,2.865,.501,.514,-6.645,-6.067)
    for x,s in ((1.046,.48),(1.72,.657),(2.47,.551)):
        agave(x,.514,-6.344,s,x)
    pots = ((0,0),(0,1),(0,3),(0,4),(1,0),(1,2),(2,1),(2,3),(2,4),(3,0),(3,4))
    for level,unit in pots:
        hand = hands[unit]
        x,y,z = bays[unit]+2.18*hand,ground+level*height,front-.318
        size = .48 if (unit+level)%3 else .346
        h = size*.72
        m.cyl(clay if unit % 2 else blue,(x,y+h/2,z),h*.426,h,8,h*.619)
        m.cyl(soil,(x,y+h+.006,z),h*.517,.017,8)
        agave(x,y+h+.012,z,size,unit+level)

    def chair(x, y):
        # Folded metal garden chair with crossed legs and a canvas back.
        z = front-.392
        for dx in (-.201,.201):
            a = x+dx
            m.beam(alloy,(a,y,z-.21),(a,y+.813,z+.276),.028)
            m.beam(rail,(a,y,z+.245),(a,y+.429,z-.227),.034)
        rect(rail,x-.235,x+.235,y+.418,y+.461,z-.226,z+.10)
        for low,high in ((.538,.677),(.704,.806)):
            m.quad(cloth,(x-.214,y+low,z-.216+.598*low),(x-.214,y+high,z-.216+.598*high),
                   (x+.214,y+high,z-.216+.598*high),(x+.214,y+low,z-.216+.598*low))
    for level,x in ((0,-9.41),(0,9.82),(1,-5.82),(2,6.42),(3,-9.14)):
        chair(x,ground+level*height)

    # Towels wrap over the square handrail and hang further on the street
    # side. The hems and creases are part of the silhouette.
    def towel(x, level, width, drop, fabric):
        y,z = ground+level*height+1.10,walk+.115
        def crease(i):
            dx = x+width*i/4
            offset = .019*(i%2)
            hem = y-drop+.012*i-offset
            return ((dx,y-.308,z+.072+offset),(dx,y,z+.048),(dx,y,z-.048),
                    (dx,hem+.077,z-.087-offset),(dx,hem+.049,z-.092-offset),
                    (dx,hem,z-.094-offset))
        for i in range(4):
            a,b = crease(i),crease(i+1)
            for j in range(5):
                m.quad(coral if j == 3 and fabric == cloth else cloth if j == 3 else fabric,
                       a[j],a[j+1],b[j+1],b[j])
    for args in ((-10.95,1,.75,.765,coral),(-10.14,1,.55,.497,cloth),(8.64,1,.63,.617,cloth),
                 (-5.35,2,.61,.695,cloth),(6.31,2,.74,.812,coral),(-11.98,3,.48,.512,cloth),
                 (9.82,3,.84,.661,coral)):
        towel(*args)

    # A few rear tenants have fitted pivoting canvas shades to the reveals.
    for level,unit in ((0,0),(0,3),(1,3),(1,4),(2,0),(3,2)):
        x = bays[unit]+.985*hands[unit]
        y = ground+level*height+2.42
        z = back+.70
        for dx in (-1.30,1.30):
            m.beam(alloy,(x+dx,y-.776,back-.08),(x+dx,y-.317,z),.034)
        m.beam(rail,(x-1.42,y-.316,z),(x+1.42,y-.316,z),.053)
        for i in range(7):
            a = x-1.4+i*.40
            fabric = cloth if i%2 else canvas
            m.quad(fabric,(a,y,back),(a,y-.297,z+.034),(a+.40,y-.297,z+.034),(a+.40,y,back))
            m.quad(fabric,(a,y-.297,z+.034),(a,y-.435,z+.034),
                   (a+.40,y-.435,z+.034),(a+.40,y-.297,z+.034))

    # Metal service boxes beneath the narrow painted strips on the end walls.
    for side in (-1,1):
        f = (side*right,0,0,side)
        u = 1.95*side
        trim(f,rail,u-.427,u+.427,.504,1.735,-.242,-.025)
        for j in range(3):
            h = .548+j*.388
            trim(f,alloy,u-.388,u+.388,h,h+.362,-.264,-.242)
            pane(f,iron,u-.305,u-.085,h+.167,h+.278,-.27)
            trim(f,iron,u+.27,u+.309,h+.111,h+.247,-.3,-.264)
        for du in (-.225,.225):
            trim(f,alloy,u+du-.033,u+du+.033,ground,.504,-.108,-.023,(0,2))
        trim(f,alloy,u-.057,u+.057,1.735,roof+.1,-.143,-.037,(0,2))
        for level in range(4):
            h = ground+level*height+2.466
            trim(f,rail,u-.078,u+.078,h,h+.068,-.161,-.029)

    # Low parapet, galvanized flashings, extractor housings and short flues.
    for x in (left,right):
        rect(wall,x-.072,x+.072,roof,roof+.316,walk,back+.074)
        rect(alloy,x-.092,x+.092,roof+.316,roof+.374,walk-.021,back+.094)
    for z in (walk+.073,back):
        rect(wall,left+.072,right-.072,roof,roof+.316,z-.072,z+.072)
        rect(alloy,left+.092,right-.092,roof+.316,roof+.374,z-.092,z+.092)
    for x,z in ((-7.49,1.34),(6.53,3.94)):
        rect(rail,x-1.265,x+1.265,roof,roof+.206,z-.77,z+.77)
        rect(wall,x-1.14,x+1.14,roof+.206,roof+.854,z-.651,z+.651)
        rect(alloy,x-1.18,x+1.18,roof+.854,roof+.916,z-.692,z+.692)
        for side in (-1,1):
            f = (x,z-side*.651,side,0)
            pane(f,iron,-1.013,1.013,roof+.298,roof+.77,-.008)
            for i in range(4):
                h = roof+.363+i*.11
                trim(f,alloy,-1.017,1.017,h,h+.034,-.062,-.008,(1,3))
        for dx in (-.55,.55):
            m.cyl(iron,(x+dx,roof+.934,z),.44,.038,12)
            m.cyl(alloy,(x+dx,roof+.974,z),.119,.061,8)
            for i in range(4):
                m.box(rail,(x+dx,roof+.967,z),(.893,.034,.027),45*i)
    for x,z,h in ((-10.35,4.76,.82),(-9.733,4.76,.649),(-2.16,-.05,1.04),
                  (-1.51,-.05,.867),(10.58,.44,.992)):
        m.cyl(rail,(x,roof+.076,z),.222,.152,8,.154)
        m.cyl(alloy,(x,roof+h*.5,z),.106,h,8)
        m.cyl(iron,(x,roof+h,z),.164,.106,8)
        m.cyl(alloy,(x,roof+h+.103,z),.197,.112,8,.088)
