"""Loma. A hillside block house, extended one roof pour at a time."""
from math import atan2, cos, degrees, sin, tau
from random import Random

from architecture.geometry import polygon


TITLE = "Дом на склоне Loma"
CATEGORY = "Жильё"


def build(m):
    cmu = [m.mat("Loma block " + str(i), c, .93, finish="concrete")
           for i, c in enumerate(("#a7a59a", "#b2afa3", "#aba99f", "#9d9e97"))]
    mortar = m.mat("Deep bed joints", "#716e62", .95, finish="concrete")
    pour = m.mat("Board formed tie beams", "#bcae98", .91, finish="concrete")
    cement = m.mat("Dusty cement", "#a29885", .92, finish="concrete")
    pink = m.mat("Oxide rose stucco", "#d88b73", .91, finish="plaster")
    lime = m.mat("Sun scoured stucco", "#e7a487", .93, finish="plaster")
    patch = m.mat("Sand and lime scratch coat", "#d4b28f", .94, finish="plaster")
    clay = m.mat("Oxblood splash coat", "#af614d", .89, finish="plaster")
    felt = m.mat("Gravelled roll roof", "#796f60", .93, finish="concrete")
    iron = m.mat("Salvaged ironwork", "#423f39", .63, .39)
    rust = m.mat("Oxidized steel", "#965938", .83, .20)
    zinc = m.mat("Old galvanizing", "#91988e", .55, .44, double_sided=True)
    tin = m.mat("Blue zinc sheets", "#729494", .47, .34, double_sided=True)
    teal = m.mat("Worn turquoise enamel", "#387575", .61, .14)
    wood = m.mat("Resawn pine", "#ae8157", .85, finish="wood")
    white = m.mat("Dusty almond paint", "#e3d3b3", .68, .06)
    brass = m.mat("Aged brass trim", "#c69650", .51, .51)
    dark = m.mat("Shade behind curtains", "#31434a", .82)
    sky = m.mat("Upper lights", "#648083", .30, .20)
    glass = m.mat("Thin pane", "#a4c7ca", .18, .24, alpha=.24)
    linen = m.mat("Unbleached cotton", "#e1c59a", .91, double_sided=True)
    honey = m.mat("Kitchen light through cotton", "#ffcb81", .75, emission=.22)
    opal = m.mat("Porch lamp diffuser", "#ffe4ac", .38, emission=.58)
    tank = m.mat("Faded graphite polyethylene", "#40484a", .69)
    blue = m.mat("Laundry blue", "#5e8a9e", .91, double_sided=True)
    sage = m.mat("Aloe skin", "#768958", .82, double_sided=True)

    west, east, front, rear = -4.8, 3.6, -3.4, 4.6
    floor, deck = .30, 3.12
    left, right, street, back = -3.0, 1.4, .05, 3.25
    lid = deck + 2.58

    def rect(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    def face(x, z, tx, tz):
        return x, z, tx, tz, degrees(atan2(-tz, tx))

    def pt(f, u, y, d):
        x, z, tx, tz, _ = f
        return x+tx*u+tz*d, y, z+tz*u-tx*d

    def trim(mat, f, u, y, d, w, h, depth):
        m.box(mat, pt(f, u, y, d), (w, h, depth), f[4])

    def panel(mat, f, a, b, low, high, d):
        m.quad(mat, pt(f,a,low,d), pt(f,a,high,d), pt(f,b,high,d), pt(f,b,low,d))

    def flake(mat, f, outline, d=.037):
        ring, cap = polygon(outline)
        for i,j,k in cap:
            m.tri(mat, pt(f,*ring[k],d), pt(f,*ring[j],d), pt(f,*ring[i],d))

    # A running bond with raked joints. Blocks hidden under intact stucco are omitted.
    rng = Random(738)

    def blocks(f, origin, a, b, y, row):
        x = origin - .2*(row % 2)
        while x < b:
            l, r = max(x,a)+.005, min(x+.40,b)-.005
            x += .40
            if r-l < .018:
                continue
            mat, d = rng.choice(cmu), rng.uniform(.007, .012)
            low, high = y+.005, y+.195
            panel(mat,f,l,r,low,high,d)
            # The two light-catching flanks fall away to the mortar plane.
            m.quad(mat,pt(f,l,high,d),pt(f,l,high+.003,0),pt(f,r,high+.003,0),pt(f,r,high,d))
            m.quad(mat,pt(f,r,low,d),pt(f,r,high,d),pt(f,r+.003,high,0),pt(f,r+.003,low,0))

    def rendered(f, a, b, y, low, high, mat):
        # Chip the edge twice per course. A narrow, exposed scratch coat
        # connects the face of the plaster to the recessed block surface.
        l0,r0 = low
        l1,r1 = high
        lm = (l0+l1)/2 + rng.uniform(-.11,.10)
        rm = (r0+r1)/2 + rng.uniform(-.09,.12)
        for q,p,qq,pp,bot,top in ((l0,r0,lm,rm,y,y+.074),(lm,rm,l1,r1,y+.074,y+.2)):
            u,v = max(a,q),min(b,p)
            uu,vv = max(a,qq),min(b,pp)
            if u >= v and uu >= vv:
                continue
            u,uu,v,vv = min(u,b),min(uu,b),max(v,a),max(vv,a)
            if uu < vv:
                m.tri(mat,pt(f,u,bot,.031),pt(f,uu,top,.031),pt(f,vv,top,.031))
            if u < v:
                m.tri(mat,pt(f,u,bot,.031),pt(f,vv,top,.031),pt(f,v,bot,.031))
            for start,end,sgn in ((u,uu,-1),(v,vv,1)):
                if start == end and start in (a,b):
                    continue
                outer = [pt(f,start,bot,.031),pt(f,end,top,.031)]
                inner = [pt(f,start+sgn*.022,bot,.005),pt(f,end+sgn*.022,top,.005)]
                if sgn < 0:
                    outer.reverse()
                    inner.reverse()
                m.quad(patch,outer[0],outer[1],inner[1],inner[0])

    def grille(f, a, b, sill, head, fancy):
        u, y, w, h = (a+b)/2, (sill+head)/2, b-a, head-sill
        count = max(4, round(w/.34)*2)
        pitch = w/count
        for s in (-1,1):
            trim(iron,f,u,y+s*(h/2-.012),.143,w+.12,.035,.038)
            for t in (-1,1):
                trim(rust,f,u+t*(w/2+.043),y+s*(h/2-.012),.065,.038,.045,.17)
        for i in range(count+1):
            trim(iron,f,a+i*pitch,y,.144,.021,h,.024)
        if not fancy:
            trim(iron,f,u,y,.161,w+.04,.031,.023)
            return
        # Paired diamonds and crimped collars welded to everyday flat bars.
        for i in range(1,count,2):
            x = a+i*pitch
            for s in (-1,1):
                p = pt(f,x,y+s*.236,.166)
                for t in (-1,1):
                    m.beam(iron,p,pt(f,x+pitch*t,y,.166),.021,.021)
                trim(brass,f,x,y+s*.236,.16,.043,.049,.043)

    def window(f, a, b, sill, head, style):
        u, y, w, h = (a+b)/2, (sill+head)/2, b-a, head-sill
        panel(dark,f,a,b,sill,head,-.195)
        panel(sky,f,a,b,head-.29,head,-.19)
        if style in ("room","kitchen"):
            drop = h*(.63 if style == "kitchen" else .42)
            panel(honey if style == "kitchen" else linen,f,a,b,head-drop,head,-.151)
            trim(wood,f,u,head-drop,-.139,w,.03,.021)
        elif style == "drape":
            for side,x in ((1,a),(-1,b)):
                for i in range(4):
                    l, r = x+side*.078*i, x+side*.078*(i+1)
                    d, dd = -.15+.023*(i%2), -.15+.023*((i+1)%2)
                    m.quad(linen,pt(f,l,sill,d),pt(f,l,head,d),pt(f,r,head,dd),pt(f,r,sill,dd))
        panel(glass,f,a,b,sill,head,-.102)
        for x in (a+.029,u,b-.029):
            trim(white,f,x,y,-.066,.062,h,.091)
        for v in (sill+.029,head-.029):
            trim(white,f,u,v,-.058,w,.063,.095)
        if h > 1:
            trim(white,f,u,head-.297,-.072,w,.039,.096)
        trim(pour,f,u,sill-.043,.011,w+.20,.086,.36)
        if style in ("room","drape","bath","kitchen"):
            grille(f,a,b,sill,head,h>1.0 and style != "room")

    def door(f, a, b, sill, head, style):
        u, w, y, h = (a+b)/2, b-a, (sill+head)/2, head-sill
        paint = teal if style == "entry" else wood
        trim(iron,f,u,y,-.135,w,h,.067)
        trim(paint,f,u,y,-.092,w-.13,h-.105,.063)
        for s in (-1,1):
            trim(white,f,u+s*(w/2-.035),y,-.017,.086,h,.153)
        trim(white,f,u,head-.028,-.016,w,.082,.158)
        trim(zinc,f,u,sill+.062,-.053,w-.15,.098,.046)
        trim(pour,f,u,sill+.015,-.042,w,.03,.25)
        for s in (-1,1):
            x = u+s*(w/2-.14)
            trim(paint,f,x,y,-.038,.106,h-.114,.06)
        for v in (sill+.165,sill+.98,head-.167):
            trim(paint,f,u,v,-.032,w-.22,.127,.067)
        trim(dark,f,u,head-.62,-.045,w-.38,.79,.055)
        for s in (-1,1):
            trim(zinc,f,u,head-.62+s*.129,-.009,w-.38,.026,.031)
        if style == "entry":
            grille(f,a+.155,b-.155,head-1.026,head-.216,True)
            for s in (-1,1):
                trim(teal,f,u+s*.176,sill+.55,-.043,.298,.58,.047)
        trim(iron,f,b-.143,sill+1.01,.021,.076,.218,.048)
        trim(brass,f,b-.187,sill+1.003,.067,.135,.037,.067)

    def wall(f, a, b, base, n, openings, coat=(), mat=pink):
        """Heights of openings and plaster boundaries are in eight-inch courses."""
        def segment(l, r, i, j):
            if r-l < .001 or i == j:
                return
            trim(mortar,f,(l+r)/2,base+.1*(i+j),-.106,r-l,.2*(j-i),.212)
            for row in range(i,j):
                bottom = base+.20*row
                if not coat:
                    blocks(f,a,l,r,bottom,row)
                    continue
                low,high = coat[row:row+2]
                blocks(f,a,l,min(r,max(low[0],high[0])+.14),bottom,row)
                blocks(f,a,max(l,min(low[1],high[1])-.14),r,bottom,row)
                rendered(f,l,r,bottom,low,high,mat)

        edge = a
        for l,r,i,j,style in openings:
            segment(edge,l,0,n)
            segment(l,r,0,i)
            segment(l,r,j,n)
            sill, head = base+i*.2,base+j*.2
            trim(pour,f,(l+r)/2,head+.088,.004,r-l+.29,.176,.13)
            for u in (l,r):
                trim(patch,f,u,(sill+head)/2,-.067,.057,head-sill,.215)
            if style in ("entry","upper","service"):
                door(f,l,r,sill,head,style)
            else:
                window(f,l,r,sill,head,style)
            edge = r
        segment(edge,b,0,n)

    ff, ef = face(0,front,1,0), face(east,0,0,1)
    bf, wf = face(0,rear,-1,0), face(west,0,0,-1)
    uf, ue = face(0,street,1,0), face(right,0,0,1)
    ub, uw = face(0,back,-1,0), face(left,0,0,-1)
    rect(cement,west-.044,east+.044,0,floor,front-.044,rear+.044)
    rect(clay,west-.062,east+.062,.121,floor-.026,front-.062,rear+.062)
    rect(pour,west-.08,east+.08,deck-.22,deck,front-.08,rear+.08)
    rect(pour,left-.095,right+.095,lid-.18,lid,street-.095,back+.095)
    for x0,x1,z0,z1,lo,hi in ((west,east,front,rear,floor,deck-.22),
                             (left,right,street,back,deck,lid-.18)):
        for x in (x0+.1,x1-.1):
            for z in (z0+.1,z1-.1):
                m.box(pour,(x,(lo+hi)/2,z),(.234,hi-lo,.234))

    street_coat = [(-3.59,.48),(-3.87,.94),(-4.33,1.52),(-4.17,1.78),(-4.35,1.41),
                   (-4.74,1.97),(-4.69,2.38),(-4.71,2.33),(-4.71,2.53),(-4.75,2.76),
                   (-4.74,2.71),(-4.69,2.51),(-4.33,2.24),(-4.12,1.48)]
    wall(ff,-4.6,3.4,floor,13,[(-3.8,-2.2,4,11,"drape"),(-1.2,0,0,11,"entry"),
                              (.8,2.4,4,11,"kitchen")],street_coat)
    wall(ef,-3.2,4.4,floor,13,[(-2.8,-1.6,8,11,"bath"),(2.8,4,4,10,"room")])
    wall(bf,-3.4,4.6,floor,13,[(-2.6,-1,4,10,"drape"),(.2,1.4,0,11,"service"),
                              (2.6,3.8,6,10,"bath")],
         [(-.37,2.37),(-.78,2.12),(-.65,2.44),(-.81,2.73),(-1,2.52),(-.86,2.26),
          (-.74,2.57),(-.69,2.42),(-.32,2.07),(-.42,2),(-.68,1.87),
          (-.54,1.83),(-.28,1.69),(-.21,1.52)],lime)
    wall(wf,-4.4,3.2,floor,13,[(-3.6,-2,4,10,"room"),(-.8,.4,4,10,"drape"),
                              (1.6,2.8,5,11,"room")],
         [(u,3.4) for u in (-.68,-1,-1.24,-1.13,-1.37,-1.65,-1.96,
                            -2.37,-2.18,-2.47,-2.31,-2.42,-2.03,-1.18)])
    wall(uf,-2.8,1.2,deck,12,[(-2.4,-1,4,10,"drape"),(-.2,.8,0,11,"upper")],
         [(u,1.38) for u in (-1.25,-1.38,-1.82,-2.25,-2.63,-2.51,-2.32,
                             -2.17,-2.44,-2.68,-2.36,-1.93,-1.47)],lime)
    wall(ue,.25,3.05,deck,12,[(1.05,2.25,4,10,"room")])
    wall(ub,-1.2,2.8,deck,12,[(-.4,.8,6,10,"bath")])
    wall(uw,-3.05,-.25,deck,12,[(-2.25,-1.05,4,10,"plain")])

    # Old repairs and wash lines stop at the deep window sills.
    flake(patch,ff,[(-3.29,.34),(-3.37,.49),(-3.12,.47),(-3.04,.68),(-2.68,.64),
                    (-2.62,.55),(-2.06,.53),(-1.93,.36),(-2.23,.38),(-2.64,.32)])
    flake(lime,ff,[(.52,1.77),(.48,2.22),(.72,2.45),(.74,1.98),(.64,2.07)])
    flake(clay,ff,[(-2.97,.91),(-2.92,1.034),(-2.65,1.03),(-2.7,.74),(-2.79,.96)])
    flake(patch,uf,[(-.97,deck+.48),(-.8,deck+.55),(-.66,deck+.42),(-.24,deck+.43),
                    (-.27,deck+.04),(-.74,deck+.03),(-.83,deck+.24)])

    def stairs(x0, x1, z, run, count, rise):
        # A continuous ZY profile avoids buried risers across the walk.
        # Each nose loses 75 mm in both directions for the visitor capsule.
        outline = [(z,0)]
        bevel = .075 if run > 0 else -.075
        for i in range(count):
            v,y = z+run*i, rise*(i+1)/count
            outline.extend(((v,y-.075),(v+bevel,y),(v+run,y)))
        end = z+count*run
        if count > 2:
            outline.extend(((end,rise-.216),(z+.216*count*run/rise,0)))
        else:
            outline.append((end,0))
        ring, cap = polygon(outline)
        a,b = [[(x,y,v) for v,y in ring] for x in (x0,x1)]
        for i,j,k in cap:
            m.tri(pour,a[i],a[j],a[k])
            m.tri(pour,b[k],b[j],b[i])
        for i in range(len(ring)):
            m.quad(pour,a[i-1],b[i-1],b[i],a[i])
        return end

    start = stairs(-1.48,.28,-5.12,.32,2,floor)
    rect(pour,-4.04,.55,0,floor,start,front-.044)
    rect(cement,-4.04,-1.48,0,floor,-4.82,start)
    rect(cement,.28,.55,0,floor,-4.82,start)
    yard = stairs(-1.61,.01,5.51,-.31,2,floor)
    rect(pour,-1.61,.01,0,floor,rear+.044,yard)

    # The porch is pieced together from corrugated roofing in two finishes.
    # The alternating low and high folds continue through the outboard hem.
    def canopy(x0, x1, z, run, height, drop):
        edge = z-run
        for x in (x0+.205,x1-.205):
            m.beam(iron,(x,height-.079,z),(x,height-drop-.067,edge+.07),.077,.106)
            if run > 1:
                v = edge+.258
                m.box(cement,(x,floor+.12,v),(.188,.24,.188))
                m.box(teal,(x,(floor+height-drop)/2,v),(.095,height-drop-floor,.095))
                m.beam(iron,(x,height-drop-.57,v),(x,height-drop-.065,v+.53),.063)
                m.box(rust,(x,floor+.249,v),(.118,.077,.118))
            else:
                m.beam(iron,(x,height-.53,z),(x,height-drop-.075,edge+.14),.045)
        for v in (.048,run-.148):
            m.box(wood,((x0+x1)/2,height-drop*v/run-.034,z-v),(x1-x0-.135,.068,.094))
        count = round((x1-x0)/.157)
        pitch = (x1-x0)/count
        for i in range(count):
            p = x0+pitch*i
            sheet = tin if (i//6)%3 != 1 else zinc
            folds = [(p,0),(p+.49*pitch,0),(p+.66*pitch,.039),
                     (p+.84*pitch,.039),(p+pitch,0)]
            for (a,y),(b,h) in zip(folds,folds[1:]):
                u,v = height-drop+y,height-drop+h
                m.quad(sheet,(a,u,edge),(a,height+y,z),(b,height+h,z),(b,v,edge))
                m.quad(sheet,(a,u-.019,edge),(a,u,edge),(b,v,edge),(b,v-.019,edge))
        m.box(zinc,((x0+x1)/2,height+.02,z-.044),(x1-x0+.03,.115,.088))

    canopy(-4.05,.62,front,1.52,2.833,.295)
    canopy(-.42,1.135,street,.68,deck+2.32,.128)

    def lamp(x, y, z):
        m.box(iron,(x,y+.10,z-.057),(.122,.19,.12))
        m.box(rust,(x,y+.15,z-.159),(.061,.053,.262))
        m.cyl(iron,(x,y+.079,z-.255),.157,.117,10,.051)
        m.cyl(opal,(x,y-.046,z-.255),.081,.146,10,.103)
        m.cyl(iron,(x,y-.124,z-.255),.088,.024,10,.099)

    lamp(-1.62,2.207,front)
    lamp(-.571,deck+1.885,street)
    trim(iron,ff,-1.646,1.74,.061,.419,.233,.061)
    trim(white,ff,-1.646,1.74,.099,.395,.204,.027)
    m.sign("738",pt(ff,-1.646,1.74,.115),.323,.144,color="#285954")
    trim(teal,ff,-1.701,1.314,.113,.404,.269,.177)
    trim(iron,ff,-1.701,1.385,.208,.31,.029,.026)
    trim(zinc,ff,-1.701,1.452,.144,.45,.03,.254)

    # Straight pour against the east gable. The upper landing is level with
    # the existing roof and keeps a gap in its parapet for the left turn.
    foot, run, count = -3.96, .30, 19
    landing = stairs(east+.08,5.06,foot,run,count,deck)
    end = 3.22
    rect(pour,east+.08,5.06,deck-.216,deck,landing,end)
    for z in (landing+.13,end-.13):
        rect(cement,east,5.04,deck-.384,deck-.216,z-.093,z+.093)
        m.box(pour,(4.91,(deck-.384)/2,z),(.216,deck-.384,.201))
        m.box(cement,(4.91,.132,z),(.294,.264,.296))

    # Each corner belongs to the first rail that reaches it.
    posts = set()

    def guard(x0, z0, x1, z1, n, base=0):
        for j in range(n+1):
            x,z = x0+(x1-x0)*j/n, z0+(z1-z0)*j/n
            key = round(x,4),round(z,4)
            if key in posts:
                continue
            posts.add(key)
            m.box(iron,(x,deck+(.993+base)/2,z),(.047,.993-base,.047))
        for h in (.475,.74,1.012):
            mat, w = (teal,.052) if h > 1 else (iron,.026)
            m.beam(mat,(x0,deck+h,z0),(x1,deck+h,z1),w)

    for x in (3.766,4.974):
        for j in range(0,count,3):
            z,y = foot+run*(j+.53),deck*(j+1)/count
            m.box(iron,(x,y+.487,z),(.047,.983,.047))
            m.box(rust,(x,y+.014,z),(.103,.037,.087))
            posts.add((round(x,4),round(z,4)))
        for h in (.438,.705,.985):
            m.beam(teal if h>.9 else iron,(x,h+deck/count,foot+.53*run),
                   (x,h+deck,landing-.47*run),.062 if h>.9 else .029)
    guard(4.974,landing-.47*run,4.974,end-.072,2)
    guard(4.974,end-.072,3.49,end-.072,2)
    guard(3.49,end-.072,3.49,rear-.108,2)
    guard(3.49,front+.10,3.49,landing-.47*run,4)
    guard(3.49,landing-.47*run,3.766,landing-.47*run,1)
    guard(3.49,rear-.108,west+.1,rear-.108,7,.21)
    guard(west+.1,rear-.108,west+.1,front+.10,7,.21)
    rect(cement,west,west+.2,deck,deck+.215,front+.2,rear)
    rect(cement,west+.2,east,deck,deck+.215,rear-.2,rear)
    for a,b in ((front+.2,landing-.47*run),(end-.048,rear-.2)):
        rect(cement,east-.2,east,deck,deck+.215,a,b)
    rect(pink,west,east,deck,deck+.266,front,front+.2)
    rect(pour,west-.025,east+.025,deck+.266,deck+.328,front-.028,front+.228)
    guard(-2.51,front+.10,3.49,front+.10,5,.328)

    # Found breeze blocks close just the west end of the drying terrace.
    for j in range(6):
        x = west+.1+j*.438
        m.box(patch,(x,deck+.658,front+.1),(.048,.66,.17))
        if j == 5:
            break
        for s in (-1,1):
            a,b = x+.216,x+.216+s*.197
            for t in (-1,1):
                m.beam(patch,(a,deck+.659+t*.327,front+.1),(b,deck+.659,front+.1),.124,.045)
    rect(pour,west+.031,-2.445,deck+.988,deck+1.044,front-.011,front+.211)

    def line(mat, points, width):
        for a,b in zip(points,points[1:]):
            m.beam(mat,a,b,width)

    # Meter socket, disconnect, mast and a drip loop to the rear service.
    trim(zinc,ff,2.973,1.58,.103,.477,.735,.183)
    trim(iron,ff,2.971,1.566,.202,.429,.69,.031)
    trim(zinc,ff,2.971,1.408,.226,.399,.335,.04)
    trim(iron,ff,3.102,1.389,.26,.046,.132,.066)
    trim(white,ff,2.901,1.472,.254,.175,.064,.019)
    for mat,r,d in ((iron,.14,.245),(zinc,.126,.30),(white,.106,.315)):
        m.profile(mat,[(2.966+r*cos(i*tau/12),1.75+r*sin(i*tau/12)) for i in range(12)],
                  front-d,front-.21)
    trim(iron,ff,2.966,1.787,.32,.107,.041,.013)
    m.beam(iron,pt(ff,2.966,1.736,.323),pt(ff,2.913,1.701,.323),.014)
    for x in (2.851,3.085):
        m.cyl(zinc,pt(ff,x,.881,.128),.029,.83,8)
        m.beam(zinc,pt(ff,x,.47,.128),pt(ff,x,.373,-.021),.056)
    m.cyl(zinc,pt(ff,2.966,3.217,.129),.042,2.632,8)
    m.cyl(iron,pt(ff,2.966,4.538,.129),.114,.112,8,.045)
    for y in (2.04,2.655,3.207,4.275):
        trim(iron,ff,2.966,y,.128,.15,.057,.118)
        if y < 4:
            trim(zinc,ff,2.966,y,.053,.204,.061,.137)
    line(iron,[(2.902,4.483,-3.53),(2.767,4.384,-3.53),(2.825,4.229,-3.53),
               (3.167,4.15,-3.53),(3.50,3.545,-3.50),(3.675,2.82,-3.475),
               (3.69,2.79,-3.21),(3.69,2.66,-1.27),(3.673,2.81,.031),
               (3.593,2.81,.031)],.021)
    for z in (-3.21,.031):
        m.box(iron,(3.642,2.81,z),(.124,.087,.081))

    # The supply from the roof tank drops on the solid strip beside the window.
    rect(felt,left-.06,right+.06,lid,lid+.048,street-.06,back+.06)
    for x in (-2.32,-1.37,-.42,.53):
        m.box(cement,(x,lid+.051,1.65),(.029,.011,3.29))
    tx,tz = -1.948,2.50
    rect(pour,tx-.728,tx+.728,lid+.042,lid+.16,tz-.703,tz+.703)
    m.cyl(tank,(tx,lid+.759,tz),.628,1.207,20)
    m.cyl(tank,(tx,lid+1.443,tz),.631,.181,20,.402)
    for h in (.238,.54,.882,1.221,1.338):
        m.cyl(tank,(tx,lid+h,tz),.663,.069,20,.653)
    m.cyl(iron,(tx,lid+1.552,tz),.269,.095,16)
    m.cyl(tank,(tx,lid+1.61,tz),.297,.055,16,.255)
    line(zinc,[(tx-.58,lid+.33,tz),(-3.188,lid+.33,tz),
               (-3.188,deck+.29,tz),(-2.976,deck+.29,tz)],.067)
    for y in (deck+.64,deck+2.01,lid+.019):
        m.box(iron,(-3.12,y,tz),(.227,.063,.118))
    m.box(brass,(-2.833,lid+.33,tz),(.137,.118,.123))
    m.box(rust,(-2.833,lid+.422,tz),(.057,.096,.228))
    line(zinc,[(tx+.564,lid+1.398,tz),(tx+.763,lid+1.462,tz),
               (tx+.915,lid+1.432,tz),(tx+.915,lid+.039,tz)],.044)

    # Short, uneven starters project from two unfinished tie columns.
    for x,z in ((right-.10,street+.10),(left+.10,street+.10),(right-.10,back-.10)):
        m.box(cement,(x,lid+.094,z),(.216,.118,.218))
        for dx,dz in ((-.061,.061),(.061,-.061),(.061,.061),(-.061,-.061)):
            m.beam(rust,(x+dx,lid+.144,z+dz),
                   (x+dx*1.25,lid+rng.uniform(.39,.75),z+dz*1.4),.021)
        m.box(rust,(x,lid+.287,z),(.187,.018,.024))
    for f,u in ((bf,4.19),(wf,-1.51),(ef,4.261)):
        m.cyl(zinc,pt(f,u,1.601,.131),.056,2.716,9)
        trim(iron,f,u,3.003,.117,.17,.135,.273)
        m.beam(zinc,pt(f,u,.255,.131),pt(f,u,.131,.344),.105)
        for h in (.47,1.601,2.78):
            trim(iron,f,u,h,.086,.146,.055,.219)

    # A window cooler is braced from below, with fins outboard of the sash.
    trim(zinc,wf,-2.81,1.425,.35,1.094,.57,.621)
    trim(iron,wf,-2.81,1.454,.67,.95,.409,.028)
    for j in range(7):
        trim(zinc,wf,-2.81,1.278+.058*j,.693,.921,.022,.052)
    for s in (-1,1):
        u = -2.81+s*.402
        m.beam(iron,pt(wf,u,.626,.015),pt(wf,u,1.124,.564),.052)
        trim(iron,wf,u,1.119,.333,.047,.061,.614)

    # The next room has only reached the stage of a little stockpile.
    def spare_block(x,y,z):
        for s in (-1,1):
            m.box(cmu[0],(x,y+.095,z+s*.082),(.388,.19,.031))
        for dx in (-.173,0,.173):
            m.box(cmu[2],(x+dx,y+.094,z),(.042,.188,.133))

    for j in range(3):
        spare_block(2.081+j*.401,deck,-2.49)
    for j in range(2):
        spare_block(2.28+j*.401,deck+.19,-2.49)
    spare_block(2.529,deck+.38,-2.49)
    for x in (1.51,2.85):
        m.box(wood,(x,deck+.043,-2.892),(.121,.086,.552))
    for i in range(6):
        m.box(wood if i%3 else cement,(2.111+.077*sin(i),deck+.125+i//2*.078,-2.983+.18*(i%2)),
              (2.24-.085*i,.076,.156),yaw=i*.74-1.42)
    for i in range(5):
        m.box(rust,(2.17,deck+.336,-2.973+i*.037),(2.13+.16*cos(i),.024,.024),yaw=.7)
    for x in (-.18,.71):
        m.box(wood,(x,lid+.107,1.58),(.113,.14,2.036))
    for i in range(3):
        m.box(zinc if i == 2 else tin,(.283,lid+.192+i*.033,1.55),
              (1.33,.031,1.97),yaw=1.5-i*1.9)
    for x in (-.216,.83):
        spare_block(x,lid+.276,1.496)

    # A sagging line of washing runs above the west parapet. Folded hems
    # and clothespins sit on the same curve as the wire.
    def wire(z):
        return -4.31,deck+1.977+.033*z-.172*(1-((z+1.225)/1.795)**2),z

    for z in (-3.02,.57):
        x,y,_ = wire(z)
        m.cyl(zinc,(x,(deck+y)/2,z),.029,y-deck+.044,7)
        m.cyl(iron,(x,deck+.111,z),.079,.222,7)
    line(iron,[wire(-3.02+i*.359) for i in range(11)],.014)
    for j,(z,w,h,mat) in enumerate(((-2.87,.77,.94,blue),(-1.929,.481,.637,linen),
                                    (-1.214,.837,.865,linen),(-.115,.482,.49,blue))):
        for a in (z+.064,z+w-.064):
            m.box(wood,wire(a),(.044,.094,.035))

        def cloth(i, drop):
            x,y,v = wire(z+i*w/6)
            return x+.029*sin(i*2.7+j)+drop*.13,y-drop*(1+.024*cos(i+j)),v+.051*drop

        for i in range(6):
            for a,b,fabric in ((0,h-.136,mat),(h-.136,h-.089,linen if j==0 else blue),(h-.089,h,mat)):
                m.quad(fabric,cloth(i,a),cloth(i+1,a),cloth(i+1,b),cloth(i,b))

    def aloe(x, y, z, k):
        m.cyl(clay,(x,y+.16*k,z),.168*k,.32*k,10,.218*k)
        m.cyl(clay,(x,y+.319*k,z),.24*k,.065*k,10)
        m.cyl(mortar,(x,y+.351*k,z),.204*k,.019*k,10)
        for i in range(17):
            a,r = 2.4*i,(.41-.017*i)*k
            dx,dz = cos(a),sin(a)
            root = (x,y+.35*k,z)
            crown = (x+r*dx*.58,y+k*(.57+i*.012),z+r*dz*.58)
            tip = (x+r*dx,y+k*(.53+i*.036),z+r*dz)
            for s in (-1,1):
                rib = (crown[0]+s*.054*k*dz,crown[1]-.057*k,crown[2]-s*.054*k*dx)
                m.tri(sage,root,rib,crown)
                m.tri(sage,crown,rib,tip)

    aloe(-3.126,floor,-4.165,.89)
    aloe(-2.612,floor,-4.363,.624)
    aloe(.935,0,-3.826,1.066)
    aloe(-.762,deck,-.479,.862)
