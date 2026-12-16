"""Mariposa, a 1920s walk-up between the trolley line and the packing district."""
from math import ceil, cos, pi, sin


TITLE = "Доходный дом Mariposa"
CATEGORY = "Жильё"


def build(m):
    brick = m.mat("Mariposa red common brick", "#ae6653", .89, finish="brick")
    clinker = m.mat("Brown clinker brick", "#89493d", .90, finish="brick")
    stone = m.mat("Buff cast limestone", "#e0cba6", .84, finish="concrete")
    base = m.mat("Exposed aggregate plinth", "#aa9887", .92, finish="concrete")
    ivory = m.mat("Old almond paint", "#d9c7aa", .68)
    pine = m.mat("Bottle green sash enamel", "#365457", .50, .09)
    door = m.mat("Varnished fir", "#8d5437", .60, finish="wood")
    iron = m.mat("Blackened escape iron", "#30363a", .57, .48)
    metal = m.mat("Patinated copper", "#50847c", .58, .36)
    zinc = m.mat("Galvanized sheet", "#899793", .48, .43)
    brass = m.mat("Worn brass", "#c79a5b", .40, .65)
    gravel = m.mat("Tar and gravel roof", "#666769", .95, finish="concrete")
    dark = m.mat("Dark rooms", "#33454e", .64)
    blue = m.mat("Cloud reflection", "#718c95", .24, .24)
    clear = m.mat("Sash glass", "#accee0", .14, .14, alpha=.19)
    glow = m.mat("Drawn lamplit curtains", "#e4aa71", .68, emission=.27)
    lamp = m.mat("Opal porch glass", "#ffe4b2", .35, emission=.68)
    linen = m.mat("Oat cotton", "#d6c6ab", .93, double_sided=True)
    jade = m.mat("Faded jade canvas", "#6f9a8d", .91, double_sided=True)
    coral = m.mat("Washed coral canvas", "#c4664a", .94, double_sided=True)

    width, front, rear = 16.30, -4.96, 6.00
    half, centre, depth = width/2, (front+rear)/2, rear-front
    ground, first, storey = .30, 3.68, 3.02
    roof = first + 4*storey
    floors = [ground] + [first + i*storey for i in range(4)]
    street = (0, front, 1, 0)
    yard = (0, rear, -1, 0)
    east = (half, centre, 0, 1)
    west = (-half, centre, 0, -1)

    # Along each elevation, u runs along the wall and d points away from it.
    def p(f, u, y, d):
        x, z, tx, tz = f
        return x + u*tx + d*tz, y, z + u*tz - d*tx

    def box(mat, f, u, y, d, w, h, t):
        m.box(mat, p(f,u,y,d), (w,h,t) if f[2] else (t,h,w))

    def bar(mat, f, a, b, w, h=None):
        m.beam(mat, p(f,*a), p(f,*b), w, h)

    def pane(mat, f, a, b, lo, hi, d):
        m.quad(mat, p(f,a,lo,d), p(f,a,hi,d), p(f,b,hi,d), p(f,b,lo,d))

    def edges(mat, f, a, b, lo, hi, back, out, sides):
        # A negative projection lines a reveal. A positive one dresses the
        # exposed edges of a moulding. Omit ends buried in adjoining masonry.
        corners = ((a,lo),(a,hi),(b,hi),(b,lo))
        for i in sides:
            x, y = corners[i]
            v, w = corners[(i+1) % 4]
            m.quad(mat, p(f,x,y,back), p(f,v,w,back), p(f,v,w,out), p(f,x,y,out))

    def trim(mat, f, a, b, lo, hi, back, out, sides=(0,1,2,3)):
        pane(mat,f,a,b,lo,hi,out)
        edges(mat,f,a,b,lo,hi,back,out,sides)

    def window(f, u, w, lo, hi, seed):
        a, b = u-w/2, u+w/2
        paired = w > 1.8
        rails = (a+.04,u,b-.04) if paired else (a+.04,b-.04)
        mid = lo + (hi-lo)*.49
        jamb = ivory if f == street or seed % 5 == 0 else pine
        edges(clinker,f,a,b,lo,hi,0,-.32,(0,1,2))
        # The blind and curtains sit between a shaded room and the glass.
        pane(glow if seed % 9 == 0 else dark,f,a,b,lo,hi,-.32)
        if seed % 9:
            pane(blue,f,a,b,mid,hi,-.31)
        for i,(l,r) in enumerate(zip(rails,rails[1:])):
            pick = (seed*7 + i*3) % 11
            cloth = (linen,linen,jade,linen,coral)[seed % 5]
            if pick in (0,1,4,8):
                pane(cloth,f,l,r,hi-(hi-lo)*(.17+.068*pick),hi,-.255)
            elif pick in (3,7):
                for x,s in ((l,1),(r,-1)):
                    m.quad(cloth,p(f,x,lo,-.269),p(f,x,hi,-.263),
                           p(f,x+s*.255,hi,-.252),p(f,x+s*.14,lo,-.251))
        pane(clear,f,a,b,lo,hi,-.217)
        for x in rails:
            trim(jamb,f,x-.040,x+.040,lo,hi,-.22,-.112,(0,2))
        for y in (lo+.034,mid,hi-.034):
            trim(jamb,f,a,b,y-.034,y+.034,-.22,-.129,(1,3))
        if f == street:
            for l,r in zip(rails,rails[1:]):
                t = (l+r)/2
                trim(jamb,f,t-.016,t+.016,mid+.035,hi-.034,-.217,-.163,(0,2))
        trim(stone if f == street else base,f,a-.112,b+.112,lo-.117,lo,-.32,.128)
        trim(clinker,f,a-.127,b+.127,hi,hi+.183,0,.068)

    def facade(f, span, openings, level, seed):
        low = floors[level]
        high = floors[level+1] if level < 4 else roof
        x = -span/2
        for i,(u,w,sill,head) in enumerate(openings):
            a,b = u-w/2, u+w/2
            pane(brick,f,x,a,low,high,0)
            pane(brick,f,a,b,head,high,0)
            if sill > low:
                pane(brick,f,a,b,low,sill,0)
                window(f,u,w,sill,head,seed+level*13+i*5)
            x = b
        pane(brick,f,x,span/2,low,high,0)

    # The street and courtyard pairs serve the parlours. Smaller single
    # sashes flank each flue on the two narrower service elevations.
    for level,y in enumerate(floors):
        head = y+(2.70 if level == 0 else 2.50)
        public = [(x,2.26,y+.74,head) for x in (-6.39,-3.32,3.32,6.39)]
        public.insert(2, (0,1.42,y+.46,y+2.60) if level else (0,2.22,y,3.35))
        facade(street,width,public,level,4)
        back = [(x,2.06,y+.80,head) for x in (-6.12,-3.06,3.06,6.12)]
        back.insert(2, (0,1.20,y+.53,head) if level else (0,1.20,y,2.55))
        facade(yard,width,back,level,16)
        for f,seed in ((east,10),(west,23)):
            facade(f,depth,[(-4.18,1.14,y+.78,head),(-2.39,1.14,y+.78,head),
                            (.12,.90,y+1.15,head),(3.44,2.13,y+.78,head)],level,seed)

    m.box(base,(0,ground/2,centre),(width,ground,depth))
    for f,span in ((street,width),(yard,width),(east,depth),(west,depth)):
        gap = 1.10 if f == street else .60 if f == yard else 0
        for a,b in (((-span/2,-gap),(gap,span/2)) if gap else ((-span/2,span/2),)):
            trim(base,f,a,b,.012,.67,0,.076)
            trim(stone,f,a,b,.67,.784,0,.112)
        trim(clinker,f,-span/2,span/2,first-.27,first-.03,0,.086)
        trim(stone,f,-span/2,span/2,first-.03,first+.067,0,.133)
        trim(clinker,f,-span/2,span/2,roof-.36,roof-.11,0,.131)
        trim(stone,f,-span/2,span/2,roof-.11,roof+.04,0,.218)

    for x in (-7.94,-1.69,1.69,7.94):
        trim(clinker,street,x-.177,x+.177,.784,roof-.24,0,.146,(0,2))
        for y in (.89,first+.10,roof-.29):
            trim(stone,street,x-.22,x+.22,y-.10,y+.10,0,.198)
    for sign in (-1,1):
        x = sign*1.41
        trim(stone,street,x-.096,x+.096,first+.05,roof-.11,0,.085,(0,2))
    for y in floors[2:]:
        trim(clinker,street,-1.24,1.24,y-.26,y+.235,0,.06)
        for x in (-.68,0,.68):
            m.quad(stone,p(street,x-.19,y,.074),p(street,x,y+.19,.074),
                   p(street,x+.19,y,.074),p(street,x,y-.19,.074))

    def step(mat, f, w, d, top):
        # A 75 mm rise over 80 mm keeps the nosing below the walking slope limit.
        profile = [(0,top-.15),(d,top-.15),(d,top-.075),(d-.08,top),(0,top)]
        left, right = ([p(f,u,y,out) for out,y in profile] for u in (-w/2,w/2))
        for i in range(len(profile)):
            m.quad(mat,left[i-1],left[i],right[i],right[i-1])
        for i in range(1,len(profile)-1):
            m.tri(mat,right[0],right[i],right[i+1])
            m.tri(mat,left[0],left[i+1],left[i])

    # Limestone portal with a recessed fanlight and a suspended copper hood.
    spring, recess = 2.43, -.81
    step(stone,street,2.50,1.08,.15)
    step(stone,street,2.50,.73,ground)
    for s in (-1,1):
        x = s*1.272
        box(stone,street,x,1.365,(recess+.225)/2,.324,2.13,.225-recess)
        box(base,street,s*1.425,.255,.34,.36,.51,.69)
        for y in (.556,2.382):
            box(stone,street,x,y,.164,.428,.10,.316)
    def arc(i, extra=0):
        t = pi*(i/13-.5)
        return (1.11+extra)*sin(t), spring+(.57+extra)*cos(t)

    for i in range(13):
        a,b = arc(i),arc(i+1)
        key = i == 6
        outer = .324 if key else .279
        m.quad(brick,p(street,*a,0),p(street,a[0],3.35,0),
               p(street,b[0],3.35,0),p(street,*b,0))
        m.quad(stone,p(street,*a,0),p(street,*b,0),
               p(street,*b,recess),p(street,*a,recess))
        m.profile(stone,[arc(i+.020),arc(i+.020,outer),arc(i+.980,outer),arc(i+.980)],
                  front-(.324 if key else .225),front+.009)
        m.tri(glow,p(street,0,spring,recess),p(street,*a,recess),p(street,*b,recess))
        if i and i % 2:
            bar(door,street,(0,spring,-.782),(*a,-.782),.035)
    box(door,street,0,1.365,-.854,2.22,2.13,.088)
    for a,b in ((-1.026,-.668),(-.49,.49),(.668,1.026)):
        trim(pine,street,a,b,.53,2.311,recess,-.767)
        pane(dark,street,a+.033,b-.033,.92,2.272,-.763)
        pane(clear,street,a+.033,b-.033,.92,2.272,-.736)
        for v in (.754,1.963):
            trim(door,street,a,b,v-.029,v+.029,-.768,-.703,(1,3))
    for x in (-.573,.573):
        trim(door,street,x-.076,x+.076,.30,spring,recess,-.665,(0,2))
    for x in (-.155,.155):
        trim(door,street,x-.017,x+.017,.92,2.272,-.74,-.697,(0,2))
    trim(door,street,-1.11,1.11,2.34,spring,recess,-.67)
    trim(brass,street,-.49,.49,.344,.501,recess,-.787)
    trim(brass,street,.501,.635,1.14,1.55,-.67,-.635)
    for h in (1.201,1.48):
        box(brass,street,.567,h,-.576,.032,.032,.135)
    box(brass,street,.567,1.34,-.51,.032,.31,.033)
    for s in (-1,1):
        x = 1.713*s
        box(iron,street,x,2.065,.228,.085,.13,.22)
        box(lamp,street,x,2.066,.359,.147,.374,.156)
        for h in (1.862,2.268):
            box(iron,street,x,h,.359,.209,.051,.223)
        for t in (-1,1):
            box(iron,street,x+.079*t,2.066,.435,.022,.365,.024)
        bar(iron,street,(s*1.30,3.396,.01),(s*1.30,2.829,1.302),.041)
    box(metal,street,0,2.76,.806,2.98,.129,1.26)
    box(pine,street,0,2.734,1.445,3.02,.312,.095)
    for y in (2.59,2.876):
        box(brass,street,0,y,1.495,3.037,.023,.037)
    m.sign("MARIPOSA",p(street,0,2.739,1.508),2.44,.245,color="#f7dfb0")
    # A bronze entryphone with paper slips under the tenant buttons.
    trim(iron,street,-1.398,-1.159,1.367,1.845,.225,.261)
    for i in range(5):
        y = 1.413+i*.079
        trim(brass,street,-1.362,-1.257,y-.029,y+.029,.261,.271)
        box(ivory,street,-1.209,y,.277,.034,.034,.039)

    # The yard door is set into a deep return below the stair windows.
    edges(base,yard,-.60,.60,ground,2.55,0,-.31,(0,1,2))
    step(base,yard,1.58,.76,.15)
    step(base,yard,1.43,.39,ground)
    box(pine,yard,0,1.425,-.342,1.20,2.25,.064)
    trim(dark,yard,-.39,.39,1.38,2.32,-.31,-.27)
    for i in range(4):
        box(zinc,yard,0,1.48+i*.234,-.254,.79,.031,.061)
    box(brass,yard,.41,1.29,-.25,.184,.04,.16)
    box(metal,yard,0,2.704,.347,1.62,.12,.721)

    # Fire escape. The gallery stays by the windows, with two distinct lanes
    # of open treads beyond it. Only the turning platforms span both lanes.
    left, a, b, right = -7.71, -6.66, -2.95, -1.90
    lane, gallery = .86, .92

    uprights = set()

    def railing(start, end):
        x,y,d = start
        x1,y1,d1 = end
        count = ceil((abs(x1-x)+abs(d1-d))/.37)
        for h,w in ((.42,.030),(1.00,.054)):
            bar(iron,street,(x,y+h,d),(x1,y1+h,d1),w)
        # Ends of the square pickets are welded into a rail and a stringer.
        for j in range(count+1):
            t = j/count
            u,lo,depth = x+(x1-x)*t, y+(y1-y)*t, d+(d1-d)*t
            key = (round(u,4),round(lo,4),round(depth,4))
            if key in uprights:
                continue
            uprights.add(key)
            size = .024 if j in (0,count) else .015
            ring = [(u+s*size,depth+r*size) for s,r in ((-1,-1),(1,-1),(1,1),(-1,1))]
            for i,pt in enumerate(ring):
                u0,v0 = ring[i-1]
                u1,v1 = pt
                m.quad(iron,p(street,u0,lo-.04,v0),p(street,u1,lo-.04,v1),
                       p(street,u1,lo+1,v1),p(street,u0,lo+1,v0))

    def grating(x0,x1,y,d):
        for j in range(5):
            box(iron,street,(x0+x1)/2,y-.027,d+(j+.5)*lane/5,x1-x0,.054,.116)

    for level,y in enumerate(floors[1:]):
        outer,inner,other = (left,a,right) if level % 2 == 0 else (right,b,left)
        lanes = 2 if level in (1,2) else 1
        tip = gallery+lanes*lane
        grating(left,right,y,gallery-lane)
        box(iron,street,(left+right)/2,y-.090,gallery,right-left,.165,.074)
        for i in range(lanes):
            grating(min(inner,outer),max(inner,outer),y,gallery+i*lane)
        box(iron,street,(outer+inner)/2,y-.105,tip,abs(outer-inner),.172,.081)
        for x,reach in ((other,gallery),(-4.84,gallery),(inner,tip),(outer,tip)):
            box(iron,street,x,y-.162,reach/2,.095,.152,reach+.05)
            if x != inner:
                box(iron,street,x,y-.58,.107,.173,.965,.126)
            anchor = outer if x == inner else x
            bar(iron,street,(anchor,y-.982,.159),(x,y-.20,reach-.08),.074,.095)
        railing((outer,y,.12),(outer,y,tip))
        railing((outer,y,tip),(inner,y,tip))
        railing((inner,y,gallery),(b if not level else other,y,gallery))
        railing((other,y,.12),(other,y,gallery))
        if level == 3:
            break
        x1 = b if level % 2 == 0 else a
        pitch = (x1-inner)/16
        d = gallery+lane*(level % 2)
        for j in range(16):
            box(iron,street,inner+pitch*(j+.5),y+storey*(j+1)/16-.027,d+lane/2,
                abs(pitch)+.016,.054,lane-.071)
        for edge in (d+.036,d+lane-.036):
            bar(iron,street,(inner,y+.042,edge),(x1,y+storey+.042,edge),.082,.175)
            railing((inner,y+.059,edge),(x1,y+storey+.059,edge))

    # The sliding drop ladder is stowed above the sidewalk.
    for x in (-2.82,-2.09):
        box(iron,street,x,first-.116,1.012,.059,2.44,.073)
        box(iron,street,x,first+.145,.957,.112,.129,.15)
    for j in range(8):
        box(iron,street,-2.455,first-1.23+j*.297,1.012,.705,.044,.048)

    # A stepped facade upstand, with a cast butterfly over the stair windows.
    deck = roof+.105
    m.box(gravel,(0,roof+.015,centre),(width-.07,.18,depth-.07))
    for f,span in ((yard,width),(east,depth-.58),(west,depth-.58)):
        box(brick,f,0,roof+.395,-.145,span,.748,.29)
        box(stone,f,0,roof+.819,-.145,span+.01,.115,.40)
    steps = ((-half,-6.84,.77),(-6.84,-3.99,1.02),(-3.99,-1.82,1.31),
             (-1.82,-1.16,1.66),(-1.16,1.16,1.99),
             (1.16,1.82,1.66),(1.82,3.99,1.31),(3.99,6.84,1.02),(6.84,half,.77))
    for a,b,h in steps:
        box(brick,street,(a+b)/2,roof+h/2,-.145,b-a,h,.29)
        box(stone,street,(a+b)/2,roof+h+.048,-.145,b-a+.042,.122,.42)
    for sign in (-1,1):
        x = sign*4.77
        trim(clinker,street,x-2.67,x+2.67,roof+.245,roof+.50,0,.056)
        for i in range(6):
            u = sign*(2.45+i*.89)
            trim(stone,street,u-.108,u+.108,roof+.221,roof+.531,0,.105)
    crest = [(-1.01,.31),(-1.01,1.26),(-.72,1.26),(-.72,1.68),
             (.72,1.68),(.72,1.26),(1.01,1.26),(1.01,.31)]
    m.profile(stone,[(x,roof+h) for x,h in crest],front-.117,front+.001)
    for sign in (-1,1):
        for mat,outline in ((metal,[(.05,.81),(.10,1.19),(.581,1.542),(.82,1.021),(.38,.855)]),
                            (pine,[(.05,.788),(.376,.826),(.615,.57),(.205,.416)])):
            m.profile(mat,[(sign*x,roof+h) for x,h in outline],front-.161,front-.113)
        bar(brass,street,(0,roof+1.01,.154),(sign*.22,roof+1.44,.154),.038)
    box(brass,street,0,roof+.826,.162,.093,.691,.082)

    # Paired terracotta liners above each chimney breast and rain leaders
    # fixed to the narrow strip of masonry between the kitchen windows.
    for f,top in ((east,roof+2.18),(west,roof+1.62)):
        u = 1.496
        box(clinker,f,u,top/2,-.134,1.02,top,.854)
        box(base,f,u,.36,.15,1.169,.72,.413)
        box(brick,f,u,top-.176,-.133,1.232,.244,1.028)
        box(stone,f,u,top-.027,-.134,1.315,.112,1.126)
        for offset in (-.24,.24):
            m.cyl(clinker,p(f,u+offset,top+.192,-.133),.164,.331,10)
            m.cyl(dark,p(f,u+offset,top+.359,-.133),.126,.013,10)
        x = -1.087
        box(zinc,f,x,roof-.19,.212,.31,.324,.255)
        bar(zinc,f,(x,roof-.32,.205),(x,roof-.54,.152),.109)
        bar(zinc,f,(x,roof-.54,.152),(x,.392,.152),.109)
        bar(zinc,f,(x,.392,.152),(x,.169,.341),.109)
        for y in floors:
            box(iron,f,x,y+.55,.099,.149,.063,.234)

    # Rooftop stair bulkhead, television aerial, flues and patched roll roofing.
    hut = (0,.87,1,0)
    m.box(brick,(0,deck+1.271,3.115),(3.61,2.542,4.49))
    m.box(iron,(0,deck+2.523,3.115),(3.83,.142,4.71))
    m.box(zinc,(0,deck+2.619,3.115),(3.909,.069,4.79))
    trim(pine,hut,.18,1.36,deck,deck+2.24,0,.071)
    trim(metal,hut,.266,1.274,deck+.022,deck+2.14,.071,.104)
    box(brass,hut,.44,deck+1.016,.138,.18,.034,.084)
    trim(iron,hut,-1.48,-.178,deck+1.24,deck+2.25,0,.084)
    pane(blue,hut,-1.396,-.262,deck+1.32,deck+2.162,.095)
    for x in (-1.015,-.652):
        trim(iron,hut,x-.029,x+.029,deck+1.32,deck+2.162,.092,.146,(0,2))
    for x in (-6.14,-3.99,-1.86,.27,2.4,4.53,6.66):
        m.box(iron,(x,deck+.004,centre),(.029,.012,depth-.55))
    for x,z,h in ((-6.02,3.86,.86),(-5.65,3.86,1.29),(5.09,.63,1.12),(5.56,.63,.78)):
        m.cyl(iron,(x,deck+.112,z),.232,.225,8,.154)
        m.cyl(zinc,(x,deck+h/2,z),.111,h,10)
        m.cyl(iron,(x,deck+h+.039,z),.209,.121,10,.067)
    mast = deck+4.52
    m.box(zinc,(1.501,deck+3.46,4.57),(.069,1.77,.069))
    for h in (mast-.70,mast-.249):
        m.box(iron,(1.378,h,4.57),(1.8,.047,.048))
        for i in range(5):
            m.box(zinc,(.624+.379*i,h+.042,4.57),(.034,.04,1.49-i*.218))
    m.beam(iron,(1.50,mast-.84,4.57),(-1.25,deck+2.65,4.57),.022)
    m.beam(iron,(1.50,mast-.84,4.57),(1.50,deck+2.65,1.14),.022)

    # Sheets on two low, sagging laundry lines, visible above the rear parapet.
    for x in (-7.16,-2.46):
        m.box(iron,(x,deck+1.029,1.82),(.062,2.058,.062))
        m.box(iron,(x,deck+2.045,1.82),(.057,.062,1.48))
        m.box(base,(x,deck+.128,1.82),(.37,.256,.37))
    for row,z in enumerate((1.21,2.43)):
        def line(t):
            return -7.16+4.70*t, deck+2.054-t*(1-t)*.784, z
        for i in range(8):
            a,b = line(i/8),line((i+1)/8)
            m.beam(iron,a,b,.018)
            if (i+row*2) % 4 == 0:
                continue
            mat = (linen,jade,coral,linen)[(i+row) % 4]
            h = (.91,.66,1.27,1.38)[(i+row) % 4]
            tip = .107+.057*sin(i*2)
            m.quad(mat,a,(a[0]+.064,a[1]-h,z+tip),(b[0]+.013,b[1]-h,z+tip*.7),
                   (b[0]-.046,b[1],z))

    # Tenants fitted individual folding shades and window coolers over time.
    def awning(f,x,y,w,cloth):
        a,b = x-w/2,x+w/2
        shade = y-.437
        edge = .887 if f == street else .45
        for u in (a+.051,b-.051):
            bar(iron,f,(u,y-1.03,-.013),(u,shade,edge-.032),.041)
            bar(iron,f,(u,y+.04,.066),(u,shade,edge-.032),.033)
        box(iron,f,x,shade,edge-.032,w,.053,.056)
        box(zinc,f,x,y+.057,.062,w+.086,.079,.161)
        for l,r,mat in ((a,a+.088,cloth),(a+.088,a+.147,linen),(a+.147,b-.147,cloth),
                        (b-.147,b-.088,linen),(b-.088,b,cloth)):
            m.quad(mat,p(f,l,shade+.026,edge),p(f,l,y+.064,.076),
                   p(f,r,y+.064,.076),p(f,r,shade+.026,edge))
            pane(mat,f,l,r,shade-.129,shade+.026,edge)
        pane(linen,f,a,b,shade-.154,shade-.129,edge)

    for level,x in ((0,3.32),(1,6.39),(3,6.39),(4,3.32)):
        awning(street,x,floors[level]+(2.70 if not level else 2.50),2.48,jade)
    for f,level in ((west,1),(west,2),(east,3)):
        awning(f,3.44,floors[level]+2.50,2.31,coral)

    for f,x,y in ((street,3.86,floors[1]+.74),(street,5.84,floors[2]+.74),
                  (east,-2.39,floors[2]+.78),(east,-4.18,floors[4]+.78),
                  (west,-4.18,floors[1]+.78),(yard,-2.55,floors[3]+.80),
                  (yard,5.61,floors[2]+.80),(yard,2.55,floors[1]+.80)):
        box(ivory,f,x,y+.25,.097,.832,.401,.647)
        trim(iron,f,x-.319,x+.317,y+.12,y+.391,.42,.434)
        for j in range(4):
            trim(zinc,f,x-.32,x+.32,y+.138+j*.072,y+.162+j*.072,.434,.456,(1,3))
        for u in (x-.286,x+.286):
            bar(iron,f,(u,y-.34,.013),(u,y+.061,.345),.043)

    for f,x,sill in ((street,-6.39,1.04),(street,-3.32,1.04),(yard,-6.12,1.10),
                     (yard,3.06,1.10),(west,3.44,1.08),(east,3.44,1.08)):
        for y in (sill+.185,sill+1.19):
            box(iron,f,x,y,.048,2.381,.046,.128)
        for j in range(10):
            box(iron,f,x+(j-4.5)*.212,sill+.676,.093,.027,1.348,.038)

    # Low, planted window boxes on the sunny return and above the stoop.
    leaf = m.mat("Pelargonium foliage", "#59784d", .87, double_sided=True)
    for f,x,y in ((street,6.39,1.04),(street,3.32,floors[2]+.74),
                  (street,6.39,floors[4]+.74),(east,3.44,floors[1]+.78),
                  (yard,-3.06,floors[2]+.80)):
        box(pine,f,x,y+.103,.169,1.59,.208,.346)
        box(metal,f,x,y+.221,.168,1.66,.059,.401)
        for u in (x-.59,x+.59):
            bar(iron,f,(u,y-.30,.05),(u,y,.318),.042)
        for j in range(15):
            u = x-.671+j*.098
            h = y+.394+.083*sin(3*u)
            for r in (-1,1):
                m.quad(leaf,p(f,u,y+.24,.18),p(f,u-.114,h-.033,.211+r*.08),
                       p(f,u+.04,h+.057,.209+r*.19),p(f,u+.107,h-.085,.21+r*.13))
            if j % 3 == 1:
                m.quad(coral,p(f,u-.061,h,.243),p(f,u-.023,h+.084,.20),
                       p(f,u+.054,h+.063,.223),p(f,u+.038,h-.015,.232))

    # Service risers and meter cabinets beside the rear exit.
    for u in (-4.59,4.59):
        trim(zinc,yard,u-.32,u+.32,.94,2.39,0,.147)
        for h in (1.19,1.63,2.07):
            trim(pine,yard,u-.281,u+.281,h-.199,h+.201,.147,.206)
            trim(blue,yard,u-.168,u+.123,h+.014,h+.142,.206,.224)
            trim(ivory,yard,u-.165,u+.026,h-.137,h-.104,.206,.225)
        for du in (-.162,.162):
            box(zinc,yard,u+du,2.88,.113,.055,1.015,.069)
        box(iron,yard,u,3.35,.124,.516,.164,.26)
    for h in (3.33,3.42):
        for i in range(8):
            ends = [(4.59*t,h-.295*(1-t*t),.211) for t in (i/4-1,(i+1)/4-1)]
            bar(iron,yard,*ends,.024)
