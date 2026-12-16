"""Six Bayshore flats over a shared garage. The street is on -Z."""
from math import cos, sin, tau


TITLE = "Квартиры Bayshore"
CATEGORY = "Жильё"


def build(m):
    olive = m.mat("Bayshore olive weatherboards", "#93936d", .79, finish="wood")
    sage = m.mat("Chalked sage lap siding", "#a4a481", .82, finish="wood")
    wine = m.mat("Bayshore claret weatherboards", "#874e49", .75, finish="wood")
    oxblood = m.mat("Old oxblood gloss", "#643c39", .59)
    ivory = m.mat("Almond sash paint", "#ebd9b8", .66)
    fir = m.mat("Sun bleached fir", "#aa8664", .85, finish="wood")
    brown = m.mat("Stained framing", "#785640", .86, finish="wood")
    putty = m.mat("Old putty stucco", "#bab19a", .89, finish="plaster")
    sand = m.mat("Sand finish stucco", "#d4c6a9", .87, finish="plaster")
    curb = m.mat("Cement parging", "#968b7d", .93, finish="concrete")
    flags = m.mat("Broom finished stoop", "#c7b9a2", .90, finish="concrete")
    tar = m.mat("Patched bitumen", "#575957", .92)
    steel = m.mat("Parkerized steel", "#394344", .58, .38)
    zinc = m.mat("Dull galvanizing", "#879592", .49, .42)
    teal = m.mat("Faded spruce enamel", "#4b6967", .57, .15)
    brass = m.mat("Tarnished brass", "#c49b62", .43, .52)
    clay = m.mat("Fired clay red", "#b86040", .68)
    denim = m.mat("Shadow behind sashes", "#304550", .48)
    blue = m.mat("Silver sky glazing", "#789eac", .21, .22)
    glass = m.mat("Bayshore clear glass", "#a5c7d7", .16, .18, alpha=.24)
    linen = m.mat("Oat roller shades", "#d9c9ae", .88, double_sided=True)
    maize = m.mat("Warm drawn curtains", "#e4ae72", .83, emission=.26, double_sided=True)
    opal = m.mat("Porch lamp diffuser", "#ffe4ad", .41, emission=.72)
    green = m.mat("Aloe leaves", "#5a8065", .82, double_sided=True)

    half, front, rear = 5.70, -6.03, 5.85
    first, storey = 3.32, 3.08
    floors = [first + i*storey for i in range(3)]
    roof = first + 3*storey
    street, yard = (0, front, 1, 0), (0, rear, -1, 0)
    east, west = (half, 0, 0, 1), (-half, 0, 0, -1)
    walls = ((street, -half, half), (east, front, rear),
             (yard, -half, half), (west, -rear, -front))

    # Each elevation has a horizontal coordinate u and a projection d.
    def p(f, u, y, d):
        x, z, tx, tz = f
        return x + u*tx + d*tz, y, z + u*tz - d*tx

    def box(mat, f, u, y, d, w, h, depth):
        m.box(mat, p(f,u,y,d), (w,h,depth) if f[2] else (depth,h,w))

    def face(mat, f, a, b, low, high, d, top=None):
        if top is None:
            top = d
        m.quad(mat, p(f,a,low,d), p(f,a,high,top), p(f,b,high,top), p(f,b,low,d))

    def edges(mat, f, a, b, low, high, inner, outer, sides=(0,1,2,3)):
        # Reverse inner and outer to line a recess instead of a projecting strip.
        ring = ((a,low), (a,high), (b,high), (b,low))
        for i in sides:
            start, end = ring[i], ring[(i+1) % 4]
            m.quad(mat, p(f,*start,inner), p(f,*end,inner),
                   p(f,*end,outer), p(f,*start,outer))

    def trim(mat, f, a, b, low, high, inner, outer, sides=(0,1,2,3)):
        face(mat,f,a,b,low,high,outer)
        edges(mat,f,a,b,low,high,inner,outer,sides)

    def window(f, a, b, sill, head, seed, bay=False):
        # A wide parlour light flanked by narrower sashes. One apartment has
        # replacement aluminium sliders instead of the original double hungs.
        w, h = b-a, head-sill
        new = bay and seed == 5
        frame = zinc if new else ivory
        rails = [a+.034, b-.034]
        if w > 2.8:
            side = w*(.25 if w > 4 else 1/3)
            rails = [a+.034, a+side, b-side, b-.034]
        elif w > 1.53:
            rails.insert(1, (a+b)/2)
        edges(oxblood if bay else putty,f,a,b,sill,head,.024 if bay else 0,-.31)
        mid = sill + h*(.67 if new or h < 1.35 else .49)
        face(denim,f,a,b,sill,mid,-.31)
        face(blue,f,a,b,mid,head,-.31)
        for i,(l,r) in enumerate(zip(rails,rails[1:])):
            code = (seed*7 + i*3) % 13
            if code in (1,2,5,7,10):
                # The fabric and its weighted hem sit well behind the pane.
                hem = head-h*(.24 + code*.058)
                cloth = maize if code == 10 else linen
                face(cloth,f,l,r,hem,head,-.238)
                trim(ivory,f,l,r,hem,hem+.034,-.24,-.216,(1,3))
            elif code in (3,6,9,12):
                for edge, sign in ((l,1),(r,-1)):
                    for j in range(3):
                        strip = (r-l)*.105
                        x0, x1 = edge+sign*j*strip, edge+sign*(j+1)*strip
                        y0, y1 = -.245+.026*(j%2), -.245+.026*((j+1)%2)
                        m.quad(maize if code==6 else linen,
                               p(f,x0,sill,y0), p(f,x0,head,y0),
                               p(f,x1,head,y1), p(f,x1,sill,y1))
            if w > 4 and i == 1:
                # No meeting rail across the fixed picture light.
                face(blue,f,l,r,mid-.21,mid,-.304)
            else:
                trim(frame,f,l,r,mid-.027,mid+.027,-.139,-.071,(1,3))
        face(glass,f,a,b,sill,head,-.14)
        for u in rails:
            trim(frame,f,u-.039,u+.039,sill,head,-.14,-.034,(0,2))
        for u in (a,b):
            trim(frame,f,u-.055,u+.055,sill,head,-.073,.063,(0,2))
        trim(frame,f,a-.085,b+.085,head,head+.106,-.16,.088)
        trim(frame,f,a-.115,b+.115,sill-.091,sill,-.18,.143)

    def stucco(f, a, b, low, high, mat, openings):
        # Each opening is bounded by the actual wall, with no slab through it.
        for l,r,sill,head,seed in openings:
            face(mat,f,a,l,low,high,0)
            if sill > low:
                face(mat,f,l,r,low,sill,0)
            face(mat,f,l,r,head,high,0)
            if seed is not None:
                window(f,l,r,sill,head,seed)
            a = r
        face(mat,f,a,b,low,high,0)

    def boards(f, a, b, y, paint, seed):
        # The exposed butt of each tapered board casts a fine horizontal
        # shadow. Cut courses at the opening instead of covering the glazing.
        edge = .32 if b-a > 2 else .26
        l, r = a+edge, b-edge
        pitch = storey/16
        for i in range(16):
            h = y+i*pitch
            mat = paint
            if (seed,i) in ((1,1),(1,2),(2,15),(3,0),(3,1)):
                mat = sage
            if seed == 5 and i < 4:
                mat = oxblood
            spans = ((a,l),(r,b)) if 4 <= i < 14 else ((a,b),)
            for start,end in spans:
                face(mat,f,start,end,h,h+pitch,.025,0)
                m.quad(mat,p(f,start,h,0),p(f,start,h,.025),
                       p(f,end,h,.025),p(f,end,h,0))
        window(f,l,r,y+4*pitch,y+14*pitch,seed,True)

    bays = ((-5.39,-.31,1.26,olive), (1.24,5.39,1.10,wine))
    for j,(a,b,depth,paint) in enumerate(bays):
        u, width, nose = (a+b)/2, b-a, front-depth
        f = (0,nose,1,0)
        for k,y in enumerate(floors):
            boards(f,a,b,y,paint,1+3*j+k)
            boards((a,0,0,-1),-front,-nose,y,paint,14+3*j+k)
            boards((b,0,0,1),nose,front,y,paint,20+3*j+k)
        for x in (a,b):
            m.box(ivory,(x,(first+roof)/2,nose),(.142,roof-first,.142))
            m.box(oxblood,(x,(first+roof)/2,front),(.115,roof-first,.116))
        # Cantilevered joists, an exposed plank soffit and a plain metal cap.
        for k in range(5):
            x = a+.18+(width-.36)*k/4
            m.box(brown,(x,first-.255,front-depth*.465),(.128,.225,depth*.96))
        for mat,base,h,over in ((fir,first-.17,.093,.03),(ivory,first-.077,.077,.106),
                                (oxblood,roof-.18,.18,.083),(ivory,roof,.151,.146),
                                (zinc,roof+.151,.047,.175)):
            m.box(mat,(u,base+h/2,front-(depth+over)/2),(width+2*over,h,depth+over))

    for k,y in enumerate(floors):
        for a,b in ((-half,bays[0][0]),(bays[1][1],half)):
            face(olive,street,a,b,y,y+storey,0)
        stucco(street,bays[0][1],bays[1][0],y,y+storey,putty,
               [(.04,.89,y+.96,y+2.52,28+k)])

    # A window air conditioner on the narrower bay rests on two angle irons.
    ac = (0,front-bays[1][2],1,0)
    ax, ay = 4.48, first+.77
    for x in (ax-.28,ax+.28):
        box(steel,ac,x,ay+.02,.12,.044,.058,.50)
        m.beam(steel,p(ac,x,ay-.33,.021),p(ac,x,ay,.35),.039)
    box(putty,ac,ax,ay+.266,.145,.746,.433,.565)
    trim(steel,ac,ax-.323,ax+.323,ay+.102,ay+.413,.42,.437)
    for i in range(6):
        h = ay+.119+i*.05
        face(zinc,ac,ax-.30,ax+.30,h,h+.036,.474,.437)
    for i in range(5):
        box(steel,ac,ax+.374,ay+.241,.084+i*.052,.014,.225,.025)

    # The basement clerestory, roll-up door and porch are separate voids in
    # the street wall. The two small cast piers are wide enough for hardware.
    ga, gb, gh = -5.28, .22, 2.55
    left, right, head = .82, 3.54, 2.83
    entry, recess = (left+right)/2, -1.14
    stucco(street,-half,half,0,first,sand,[
        (ga,gb,0,gh,None),(left,right,0,head,None),(4.03,5.25,1.25,2.48,31)])
    for a,b in ((-half,ga),(gb,left),(right,half)):
        trim(curb,street,a,b,0,.409,0,.057)
        trim(putty,street,a,b,.409,.47,0,.082)
    for i in range(7):
        box(steel,street,4.118+.174*i,1.865,.104,.024,1.201,.024)
    for h in (1.42,2.29):
        box(steel,street,4.64,h,.112,1.345,.045,.045)

    # Rolled ribs have two different slopes and a flat highlight. A short
    # group above the rubber bottom seal has been replaced with bare zinc.
    gx, gw = (ga+gb)/2, gb-ga
    edges(putty,street,ga,gb,0,gh,0,-.254)
    for s in (-1,1):
        x = gx+s*(gw/2-.056)
        box(steel,street,x,gh/2,-.174,.116,gh,.161)
        box(zinc,street,x,gh/2,-.083,.073,gh,.037)
        trim(curb,street,x+s*.125-.046,x+s*.125+.046,.47,gh+.17,0,.046)
    trim(putty,street,ga-.129,gb+.129,gh,gh+.22,0,.056)
    trim(zinc,street,ga-.172,gb+.172,gh+.193,gh+.235,.051,.157)
    profile = ((0,-.247),(.018,-.212),(.071,-.212),(.092,-.247),(.101,-.247))
    for i in range(24):
        y = .126+i*.101
        mat = zinc if i in (2,3) else teal
        for (h0,d0),(h1,d1) in zip(profile,profile[1:]):
            face(mat,street,ga+.063,gb-.063,y+h0,y+h1,d0,d1)
    box(steel,street,gx,.084,-.198,gw-.136,.123,.119)
    box(zinc,street,gx,.143,-.142,gw-.171,.063,.050)
    for x in (gx-1.22,gx+1.22):
        for dx in (-.11,.11):
            box(steel,street,x+dx,.524,-.182,.041,.087,.113)
        box(zinc,street,x,.524,-.123,.266,.031,.034)
    box(steel,street,gx,.856,-.181,.119,.162,.083)
    box(brass,street,gx,.856,-.132,.059,.059,.027)
    box(ivory,street,gx,1.614,-.197,1.086,.278,.047)
    box(oxblood,street,gx,1.614,-.169,1.049,.241,.015)
    m.sign("KEEP CLEAR", p(street,gx,1.614,-.158), .926,.141,color="#f7e7c2")
    # A low ramp meets the shutter and the road end of the apron at grade.
    m.quad(flags,p(street,ga,0,.92),p(street,ga,.035,-.25),
           p(street,gb,.035,-.25),p(street,gb,0,.92))
    for x in (ga,gb):
        side = [p(street,x,0,.92),p(street,x,.035,-.25),p(street,x,0,-.25)]
        m.tri(curb,*(side if x == gb else side[::-1]))
    for x in (gx-.97,gx+.97):
        m.beam(curb,p(street,x,.003,.91),p(street,x,.036,-.23),.012,.006)

    # The 70 mm bevel on both nosings gives the visitor capsule a 43° slope
    # on the approach. The second tread continues into the full-depth porch.
    step, cut = .136, .070
    landing = 2*step
    run = [(.94,0),(.94,step-cut),(.865,step),(.57,step),(.57,landing-cut),
           (.495,landing),(recess,landing)]
    for (d0,y0),(d1,y1) in zip(run,run[1:]):
        mat = flags if d0 != d1 else curb
        face(mat,street,left,right,y0,y1,d0,d1)
    for x,sign in ((left,-1),(right,1)):
        for d0,d1,y0,y1 in ((.94,.865,step-cut,step),(.865,.57,step,step),
                             (.57,.495,landing-cut,landing),(.495,0,landing,landing)):
            side = [p(street,x,0,d0),p(street,x,y0,d0),
                    p(street,x,y1,d1),p(street,x,0,d1)]
            m.quad(curb,*(side if sign > 0 else side[::-1]))
        box(oxblood,street,x+sign*.042,1.636,.024,.15,2.39,.165)
    edges(putty,street,left,right,0,head,0,recess,(0,1,2))
    trim(oxblood,street,left-.128,right+.128,head,head+.141,0,.128)
    for x in (left+.038,right-.038):
        box(curb,street,x,.384,recess/2,.076,.226,-recess)
    box(steel,street,entry,head-.041,-.304,.55,.084,.307)
    box(opal,street,entry,head-.103,-.304,.466,.054,.235)
    # Number tile and the old six-button intercom on the accessible pier.
    box(oxblood,street,.52,1.908,.045,.445,.296,.092)
    m.sign("618",p(street,.52,1.912,.096),.374,.194,color="#fff0ca")
    box(steel,street,.52,1.379,.047,.244,.421,.096)
    trim(zinc,street,.419,.621,1.188,1.571,.093,.106)
    for i in range(3):
        y = 1.219+.068*i
        for x in (.47,.57):
            trim(ivory,street,x-.033,x+.031,y,y+.026,.106,.112)
            box(brass,street,x,y+.043,.117,.037,.021,.022)
    for i in range(5):
        y = 1.451+i*.02
        face(steel,street,.446,.594,y,y+.011,.109)

    # A glazed pair and two fixed sidelights sit at the back of the recess.
    box(oxblood,street,entry,head/2,recess-.054,right-left,head,.108)
    for x in (entry-.985,entry+.985):
        box(ivory,street,x,1.534,recess+.027,.09,2.524,.139)
    for x in (entry-1.182,entry+1.182):
        trim(teal,street,x-.126,x+.126,.685,2.453,recess,recess+.029)
        face(blue,street,x-.097,x+.097,.731,2.387,recess+.037)
    for sign in (-1,1):
        x = entry+sign*.472
        paint = clay if sign == -1 else wine
        trim(paint,street,x-.462,x+.462,.296,2.441,recess,recess+.049)
        trim(oxblood,street,x-.34,x+.34,.543,1.09,recess+.049,recess+.068)
        trim(paint,street,x-.302,x+.302,.583,1.052,recess+.068,recess+.084)
        trim(brass,street,x-.415,x+.415,.335,.455,recess+.049,recess+.064)
        trim(ivory,street,x-.327,x+.327,1.283,2.302,recess+.049,recess+.081)
        face(denim,street,x-.294,x+.294,1.321,2.267,recess+.083)
        face(glass,street,x-.294,x+.294,1.321,2.267,recess+.102)
        for col in (-1,1):
            box(ivory,street,x+col*.10,1.792,recess+.111,.027,.966,.047)
        pull = x-sign*.387
        box(steel,street,pull,1.305,recess+.068,.083,.32,.034)
        box(brass,street,pull,1.392,recess+.102,.043,.043,.034)
        for dx in (0,sign*.134):
            box(brass,street,pull+dx,1.261,recess+.104,.029,.033,.107)
        box(brass,street,pull+sign*.067,1.261,recess+.164,.168,.034,.039)
        trim(maize,street,x-.444,x+.444,2.512,2.758,recess,recess+.015)
        for u in (-.163,.163):
            box(ivory,street,x+u,2.632,recess+.034,.039,.253,.057)
    box(steel,street,entry,.286,recess+.09,1.913,.033,.21)
    box(brown,street,entry,landing+.006,recess+.531,1.12,.012,.569)
    # Six mail doors on the inside return have a free approach from the landing.
    mail = (left,front,0,1)
    box(steel,mail,.54,1.51,.067,.896,.81,.14)
    for col in range(2):
        for row in range(3):
            x, y = .321+.436*col, 1.252+.258*row
            trim(teal if col+row == 3 else zinc,mail,x-.208,x+.208,y-.121,y+.121,.135,.159)
            trim(steel,mail,x-.161,x+.161,y+.037,y+.083,.159,.168)
            trim(ivory,mail,x-.122,x+.029,y-.067,y-.017,.159,.162)
            box(brass,mail,x+.121,y-.034,.168,.037,.037,.024)

    def aloe(x, y, z, scale):
        def place(h):
            return x, y+h*scale, z
        m.cyl(clay,place(.185),.147*scale,.37*scale,12,.226*scale)
        m.cyl(wine,place(.357),.241*scale,.07*scale,12)
        m.cyl(brown,place(.393),.216*scale,.018*scale,12)
        for i in range(14):
            angle = i*2.4
            length, h = .46-.025*i, .66+.035*i
            def leaf(r, height, side=0):
                return (x+scale*(r*cos(angle)-side*sin(angle)),y+scale*height,
                        z+scale*(r*sin(angle)+side*cos(angle)))
            for side in (-.062,.062):
                blade = leaf(length*.56,h-.064,side)
                crease = leaf(length*.53,h-.139)
                m.tri(green,leaf(.047,.385),blade,crease)
                m.tri(green,crease,blade,leaf(length,h-.17+.016*i))

    aloe(4.516,0,front-.53,1.02)
    aloe(5.036,0,front-.366,.64)

    # Modest party walls. The vents, service risers and larger windows are
    # kept in different vertical runs so the lines can go all the way up.
    for side,(f,a,b) in enumerate((walls[1],walls[3])):
        lights = [(-3.78,-2.36,1.53,2.52,32),(2.39,4.14,1.74,2.53,34)]
        stucco(f,a,b,0,first,sand,lights)
        trim(curb,f,a,b,0,.409,0,.057)
        for k,y in enumerate(floors):
            lights = [(-3.78,-2.36,y+.88,y+2.52,35+5*side+k),
                      (2.39,4.14,y+.83,y+2.52,42+5*side+k)]
            if not side or k != 1:
                lights.insert(1,(.39,1.29,y+1.40,y+2.47,51+3*side+k))
            else:
                trim(sand,f,.27,1.42,y+1.31,y+2.63,0,.017)
            stucco(f,a,b,y,y+storey,putty,lights)
        for u in (-4.91,4.99):
            box(zinc,f,u,(roof+.22)/2,.121,.121,roof+.22,.125)
            for h in (.63,2.79,4.52,7.58,10.64,12.08):
                box(steel,f,u,h,.105,.172,.051,.207)
            box(zinc,f,u,roof+.209,.078,.304,.283,.227)
            m.beam(zinc,p(f,u,.271,.123),p(f,u,.089,.256),.128)
        for u in (-1.52,-1.34):
            m.cyl(zinc,p(f,u,6.17,.071),.036,12.34,8)
            for h in (.58,2.67,4.79,7.87,10.95):
                box(steel,f,u,h,.063,.135,.048,.125)
        for y in floors:
            box(steel,f,-1.43,y+.47,.089,.315,.302,.172)
            trim(zinc,f,-1.558,-1.301,y+.34,y+.584,.164,.189)
            for i in range(5):
                v = y+.367+i*.04
                face(steel,f,-1.537,-1.325,v,v+.021,.193)
        # A low cable sags between wall clips just below the floor line.
        for u0,u1 in ((-4.91,-1.43),(-1.43,1.84),(1.84,4.99)):
            def cable(t):
                return p(f,u0+(u1-u0)*t,6.18-.48*t*(1-t),.106)
            for i in range(4):
                m.beam(steel,cable(i/4),cable((i+1)/4),.024)
            box(steel,f,u1,6.18,.065,.132,.093,.149)
        trim(putty,f,-1.99,1.56,.418,2.28,0,.019)
    # Paired rows of electrical meters and a bare conduit cabinet on the alley.
    box(steel,east,-.09,1.397,.103,1.289,1.051,.199)
    box(zinc,east,-.09,1.967,.127,1.38,.093,.265)
    for col in range(3):
        u = -.51+col*.423
        box(zinc,east,u,.567,.11,.089,.622,.098)
        for y in (1.149,1.637):
            trim(zinc,east,u-.204,u+.204,y-.236,y+.236,.194,.218)
            for j in range(12):
                a, b = tau*j/12, tau*(j+1)/12
                x0,y0 = u+.127*cos(a), y+.127*sin(a)
                x1,y1 = u+.127*cos(b), y+.127*sin(b)
                m.tri(ivory,p(east,u,y,.288),p(east,x1,y1,.288),p(east,x0,y0,.288))
                m.quad(steel,p(east,x0,y0,.218),p(east,x0,y0,.288),
                       p(east,x1,y1,.288),p(east,x1,y1,.218))
            face(steel,east,u-.081,u+.081,y+.019,y+.058,.29)
            m.beam(steel,p(east,u,y-.072,.292),p(east,u+.046,y+.006,.292),.012)
    box(zinc,west,-.036,1.245,.113,.95,1.49,.192)
    trim(steel,west,-.066,-.034,.52,1.984,.207,.226)
    for x in (-.273,.182):
        for i in range(6):
            h = .643+i*.042
            face(steel,west,x-.139,x+.139,h,h+.025,.214)
        box(steel,west,x,1.368,.232,.117,.047,.061)

    def service_door(u, y):
        edges(putty,yard,u-.53,u+.53,y,y+2.22,0,-.167)
        trim(teal,yard,u-.53,u+.53,y,y+2.22,-.18,-.087)
        for x in (u-.536,u+.536):
            box(ivory,yard,x,y+1.112,-.013,.111,2.224,.146)
        box(ivory,yard,u,y+2.225,-.021,1.193,.114,.187)
        trim(steel,yard,u-.41,u+.41,y+1.09,y+2.031,-.088,-.054)
        face(blue,yard,u-.354,u+.354,y+1.161,y+1.968,-.051)
        box(brass,yard,u+.362,y+.963,-.019,.144,.053,.138)

    stucco(yard,-half,half,0,first,sand,[
        (-4.08,-2.24,1.26,2.48,57),(-.53,.53,0,2.22,None),(2.24,4.08,1.26,2.48,59)])
    service_door(0,0)
    for a,b in ((-half,-.59),(.59,half)):
        trim(curb,yard,a,b,0,.409,0,.057)
    for k,y in enumerate(floors):
        stucco(yard,-half,half,y,y+storey,putty,[
            (-4.243,-2.807,y+.92,y+2.52,60+k),(-2.39,-1.33,y,y+2.22,None),
            (-.423,.423,y+1.09,y+2.43,64+k),(1.33,2.39,y,y+2.22,None),
            (2.807,4.243,y+.92,y+2.52,68+k)])
        for u in (-1.86,1.86):
            service_door(u,y)

    # Six stacked utility porches. Each deck is carried by a ledger and a
    # continuous pair of posts with knees, not by the railings.
    for u in (-2.77,2.77):
        a,b = u-1.855,u+1.855
        for x in (a,b):
            box(curb,yard,x,.114,1.395,.287,.228,.287)
            box(steel,yard,x,.249,1.395,.209,.092,.209)
            box(brown,yard,x,(floors[-1]+1.37)/2,1.395,.164,floors[-1]+.86,.164)
        for k,y in enumerate(floors):
            for d in (.107,1.395):
                box(brown,yard,u,y-.22,d,3.98,.253,.139)
            for x in (a,u,b):
                box(brown,yard,x,y-.131,.778,.13,.166,1.54)
                if x != u:
                    m.beam(brown,p(yard,x,y-.851,1.395),
                           p(yard,x,y-.237,.718),.116,.123)
                    m.beam(brown,p(yard,x,y-.851,1.395),
                           p(yard,x+(.605 if x == a else -.605),y-.27,1.395),.116,.123)
            for i in range(9):
                mat = brown if (i+k)%7 == 0 else fir
                box(mat,yard,u,y-.037,.086+.172*i,3.962,.074,.165)
            for h,w,d in ((.167,.089,.082),(.914,.095,.082),(1.018,.069,.162)):
                box(fir,yard,u,y+h,1.395,b-a,w,d)
                for x in (a,b):
                    box(fir,yard,x,y+h,.689,d,w,1.38)
            box(brown,yard,u,y+.489,1.395,.118,.982,.122)
            for i in range(1,20):
                if i != 10:
                    box(fir,yard,a+(b-a)*i/20,y+.53,1.395,.062,.76,.045)
            for x in (a,b):
                for i in range(1,7):
                    box(fir,yard,x,y+.53,i*.196,.056,.76,.072)
        x,_,z = p(yard,u+(1 if u > 0 else -1),0,.48)
        aloe(x,floors[1 if u < 0 else 0],z,.81)
    # Towels fold over a rail at two different levels, leaving the doors clear.
    for x,y,w,h,cloth in ((-3.98,floors[0],.78,.72,linen),(-2.95,floors[0],.49,.43,maize),
                          (1.33,floors[2],.97,.83,linen)):
        for i in range(6):
            l, r = x+w*i/6, x+w*(i+1)/6
            def hem(u,j):
                return p(yard,u,y+1.059-h+.021*sin(j*1.72),1.523+.043*cos(j*2.64))
            m.quad(cloth,hem(l,i),p(yard,l,y+1.059,1.497),
                   p(yard,r,y+1.059,1.497),hem(r,i+1))
        face(cloth,yard,x,x+w,y+1.059,y+1.059,1.497,1.283)
        face(cloth,yard,x,x+w,y+.666,y+1.059,1.25,1.283)

    # A low tar roof with a folded edge and a single sawtooth light above
    # the stair. The two kitchen stacks terminate behind the parapet line.
    centre, depth = (front+rear)/2, rear-front
    m.quad(curb,(-half,0,front),(half,0,front),(half,0,rear),(-half,0,rear))
    for x in (-half,half):
        for z in (front,rear):
            m.box(putty,(x,first/2,z),(.15,first,.15))
            m.box(olive,(x,(roof+first)/2,z),(.139,roof-first,.139))
    m.box(tar,(0,roof-.047,centre),(2*half,.168,depth))
    for f,a,b in walls:
        u = (a+b)/2
        box(olive,f,u,first-.131,.013,b-a+.18,.245,.151)
        box(oxblood,f,u,first+.023,.025,b-a+.234,.074,.189)
        box(putty,f,u,roof+.171,-.101,b-a,.378,.202)
        box(olive,f,u,roof+.16,.018,b-a+.135,.306,.129)
        box(zinc,f,u,roof+.365,-.072,b-a+.223,.089,.37)
    m.box(steel,(.426,roof+.136,.86),(1.691,.223,2.775))
    m.profile(zinc,[(-.337,roof+.236),(1.19,roof+.236),
                    (1.19,roof+.37),(-.337,roof+.787)],-.46,2.18)
    for i in range(5):
        z = -.48+i*.671
        if i < 4:
            m.quad(blue,(-.367,roof+.816,z),(-.367,roof+.816,z+.671),
                   (1.217,roof+.39,z+.671),(1.217,roof+.39,z))
        m.beam(steel,(-.39,roof+.821,z),(1.24,roof+.382,z),.053,.054)
    for x,y in ((-.37,.815),(1.212,.39)):
        m.box(steel,(x,roof+y,.86),(.064,.061,2.736))
    for x,z,h in ((-4.19,-1.23,.68),(3.98,3.54,.877)):
        m.box(steel,(x,roof+.084,z),(.651,.137,.647))
        m.cyl(zinc,(x,roof+.134+h/2,z),.151,h,12)
        m.cyl(steel,(x,roof+h+.16,z),.139,.11,12)
        m.cyl(zinc,(x,roof+h+.264,z),.243,.117,12,.088)
