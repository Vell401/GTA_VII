"""A five-storey timber apartment house on a public stair cut into the hill."""
from math import atan2, ceil, cos, degrees, hypot, pi, sin


TITLE = "Дом Seacliff Walk-up"
CATEGORY = "Жильё"


def build(m):
    blue = m.mat("Seacliff ink blue weatherboards", "#64798b", .80, finish="wood")
    lap = m.mat("Seacliff lap edges", "#7d929d", .79)
    sea = m.mat("Painted oriel panels", "#8fa8a8", .73)
    cream = m.mat("Buttercream redwood moulding", "#eeddbc", .66)
    ivory = m.mat("Carved ivory highlights", "#fff1d2", .62)
    bottle = m.mat("Ocean green joinery", "#38575b", .68)
    walnut = m.mat("Oiled mahogany", "#654439", .62, finish="wood")
    persimmon = m.mat("Persimmon enamel", "#df7047", .48)
    ochre = m.mat("Gilt ochre carving", "#c89b5d", .55)
    pale = m.mat("Cream sandstone", "#cfb79a", .89, finish="concrete")
    stone = m.mat("Salt weathered buff masonry", "#aa9180", .87, finish="plaster")
    brick = m.mat("Clinker brick retaining vaults", "#a97c68", .90, finish="brick")
    treads = m.mat("Granite stair flags", "#c5bdac", .88, finish="concrete")
    iron = m.mat("Blackened fire escape iron", "#36454a", .55, .50)
    zinc = m.mat("Zinc nosings and flashings", "#839393", .43, .47)
    copper = m.mat("Verdigris sheet copper", "#688e89", .47, .44)
    brass = m.mat("Rolled brass and latches", "#ba9764", .36, .62)
    roof = m.mat("Graphite roofing felt", "#535c61", .89)
    glass = m.mat("Smoky sash glass", "#4d737f", .22, .21)
    sky = m.mat("Pale clerestory glass", "#9ab5bd", .24, .18)
    linen = m.mat("Oat linen", "#ded4b8", .94)
    coral = m.mat("Dusty rose linen", "#c98f80", .90)
    opal = m.mat("Stair lantern opal", "#ffe4a8", .36, emission=.32)

    left, right, front, rear = -5.00, 2.82, -6.12, 7.14
    floor_h = 3.24
    roof_y = 5 * floor_h
    bay_centres = (-3.29, 1.10)

    def frame(x, z, tx=1., tz=0.):
        length = hypot(tx, tz)
        return x, z, tx/length, tz/length, degrees(atan2(-tz, tx))

    def p(f, u, y, out):
        x, z, tx, tz, _ = f
        return x+tx*u+tz*out, y, z+tz*u-tx*out

    def member(mat, f, u, y, out, w, h, d):
        m.box(mat, p(f, u, y, out), (w, h, d), f[4])

    def panel(mat, f, a, b, low, high, out=0., deep=.32):
        if b-a > .0001 and high-low > .0001:
            member(mat, f, (a+b)/2, (low+high)/2, out-deep/2, b-a, high-low, deep)

    def pane(mat, f, a, b, low, high, out):
        m.quad(mat, p(f,a,low,out), p(f,a,high,out), p(f,b,high,out), p(f,b,low,out))

    def trim(mat,f,u,y,out,w,h,d,caps):
        # Only the exposed edges of a mortised length of trim need faces.
        a,b,lo,hi = u-w/2,u+w/2,y-h/2,y+h/2
        face = [(a,lo),(a,hi),(b,hi),(b,lo)]
        outer = [p(f,x,v,out+d/2) for x,v in face]
        inner = [p(f,x,v,out-d/2) for x,v in face]
        m.quad(mat,*outer)
        for i in caps:
            m.quad(mat,inner[i-1],inner[i],outer[i],outer[i-1])

    def tile(mat, f, outline, out, back, free=False):
        # Convex castings on a facade, with visible returns.
        area = sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(outline, outline[1:]+outline[:1]))
        ring = outline if area < 0 else outline[::-1]
        cap = [p(f,u,y,out) for u,y in ring]
        inner = [p(f,u,y,back) for u,y in ring]
        for i in range(1,len(ring)-1):
            m.tri(mat,cap[0],cap[i],cap[i+1])
            if free:
                m.tri(mat,inner[0],inner[i+1],inner[i])
        for i in range(len(ring)):
            m.quad(mat,inner[i-1],inner[i],cap[i],cap[i-1])

    street = frame(0,front)
    stepside = frame(right,0,0,1)
    west = frame(left,0,0,-1)
    backwall = frame(0,rear,-1,0)

    def sash(f, u, sill, head, w, shade=False, paired=False):
        a, b = u-w/2, u+w/2
        mid = sill + (head-sill)*.51
        pane(glass,f,a,b,sill,head,-.129)
        pane(sky,f,a+.025,b-.025,mid,head-.027,-.116)
        if shade:
            pane(linen,f,a+.044,b-.044,head-(head-sill)*.32,head-.039,-.104)
        for s in (a,b):
            trim(cream,f,s,(sill+head)/2,.018,.091,head-sill+.13,.164,(1,3))
        trim(bottle,f,u,mid,-.041,w-.032,.068,.107,(0,2))
        if paired:
            trim(cream,f,u,(sill+head)/2,-.028,.080,head-sill,.139,(1,3))
        trim(cream,f,u,head+.022,.025,w+.21,.122,.178,range(4))
        trim(cream,f,u,sill-.022,.049,w+.23,.109,.254,range(4))

    def arch(f,u,y,rx,ry,band,mat,out,back,sections=11):
        def arc(j, extra):
            t = pi*j/sections
            return u+(rx+extra)*cos(t), y+(ry+extra)*sin(t)
        for j in range(sections):
            keystone = j == sections//2
            lip = band+(.045 if keystone else 0)
            tile(ochre if keystone else mat, f,
                 [arc(j,0),arc(j,lip),arc(j+1,lip),arc(j+1,0)],out+(.021 if keystone else 0),back)

    def portal(f,u,y,w,upper):
        a,b = u-w/2,u+w/2
        spring, rise = y+2.10,.56
        member(walnut,f,u,y+1.33,-.415,w,2.66,.105)
        pane(sky,f,a+.047,b-.047,spring-.08,spring+rise,-.346)
        for i in range(1,6):
            theta = pi*i/6
            m.beam(brass,p(f,u,spring,-.297),
                   p(f,u+(w/2-.048)*cos(theta),spring+.515*sin(theta),-.297),.032)
        # Fill the rectangular corners around the recessed elliptical fanlight.
        n = 12
        for j in range(n):
            l,r = pi*(j+1)/n,pi*j/n
            q0,q1 = (u+w/2*cos(l),spring+rise*sin(l)),(u+w/2*cos(r),spring+rise*sin(r))
            tile(stone if not upper else blue,f,[q0,(q0[0],spring+.72),(q1[0],spring+.72),q1],0,-.39)
        arch(f,u,spring,w/2,rise,.135,cream if upper else pale,.124,-.07)
        for s in (a,b):
            member(cream if upper else pale,f,s,y+1.035,.035,.20,2.07,.227)
            member(bottle if upper else stone,f,s,y+.17,.061,.274,.32,.28)
        for s in (-1,1):
            c = u+s*w/4
            member(persimmon if upper else walnut,f,c,y+1.047,-.306,w*.491,2.094,.083)
            member(brass if upper else bottle,f,c,y+1.43,-.245,w*.359,.907,.054)
            pane(glass,f,c-w*.150,c+w*.150,y+1.035,y+1.817,-.209)
            member(cream,f,c,y+1.535,-.190,.036,.83,.035)
            member(cream if upper else ochre,f,c,y+.542,-.250,w*.355,.485,.050)
            member(persimmon if upper else walnut,f,c,y+.542,-.215,w*.30,.391,.034)
        member(brass,f,u+.115,y+.99,-.171,.040,.32,.089)
        member(cream,f,u,spring,-.232,w+.028,.098,.113)
        member(pale,f,u,y+.016,-.10,w+.10,.044,.66)
        # Six bell buttons and the street number belong to the common stair.
        bx = u+w/2+.34
        member(bottle,f,bx,y+1.40,.040,.322,.52,.082)
        m.sign("88" if upper else "86",p(f,bx,y+1.525,.085),.239,.153,yaw=f[4],color="#f4d6a0")
        for row in range(3):
            for col in (-1,1):
                member(brass,f,bx+col*.068,y+1.331-row*.062,.092,.047,.034,.031)

    def wall(f, a, b, y, height, mat, holes):
        def skin(lo,hi,bottom,top):
            if hi-lo > .0001 and top-bottom > .0001:
                pane(mat,f,lo,hi,bottom,top,0)
        last = a
        for u,w,sill,head,kind in sorted(holes):
            lo,hi = u-w/2,u+w/2
            skin(last,lo,y,y+height)
            skin(lo,hi,y,y+sill)
            skin(lo,hi,y+head,y+height)
            depth = -.423 if kind in ("lower","upper") else -.188
            hole = [(lo,y+sill),(hi,y+sill),(hi,y+head),(lo,y+head)]
            for i,(u0,h0) in enumerate(hole):
                u1,h1 = hole[i-1]
                m.quad(mat,p(f,u1,h1,0),p(f,u1,h1,depth),p(f,u0,h0,depth),p(f,u0,h0,0))
            if kind in ("lower","upper"):
                portal(f,u,y+sill,w,kind=="upper")
            elif kind == "service":
                member(bottle,f,u,y+sill+1.10,-.129,w,2.20,.12)
                pane(sky,f,lo+.14,hi-.14,y+sill+1.18,y+sill+1.99,-.062)
                member(brass,f,hi-.16,y+sill+.98,-.026,.108,.042,.08)
            else:
                sash(f,u,y+sill,y+head,w,kind=="shade",w>1.49)
            last = hi
        skin(last,b,y,y+height)

    # Upper apartments have alternating egress sashes on the stair elevation.
    near, far = (-6.055,-4.945),(-2.16,-1.05)
    entry_u = -.09
    m.quad(stone,(left,0,front),(right,0,front),(right,0,rear),(left,0,rear))
    for level in range(5):
        y = level*floor_h
        slab_y = y-.04 if level else .04
        m.box(stone if not level else blue,((left+right)/2,slab_y,(front+rear)/2),
              (right-left-.28,.08,rear-front-.28))
        facade = ([(c,1.66,.62,2.55,"plain") for c in bay_centres]+
                  [(-1.095,1.63,.18,3.00,"lower")] if not level else
                  [(-1.095,.84,.83,2.57,"plain")])
        wall(street,left,right,y,floor_h,stone if not level else blue,facade)
        if not level:
            side = [(-5.09,1.11,1.63,2.76,"plain"),(-3.16,1.01,2.02,2.78,"plain")]
        else:
            landing = near if level%2 else far
            side = [(sum(landing)/2,.99,.59,2.55,"plain"),(-3.53,.84,.95,2.48,"plain")]
            if level == 1:
                side += [(entry_u,1.62,0.,2.82,"upper"),(2.64,1.02,1.32,2.71,"plain")]
            else:
                side += [(.38,1.15,.84,2.53,"shade" if level==3 else "plain"),
                         (2.99,1.38,.83,2.53,"plain"),(5.83,1.34,.83,2.53,"shade" if level==2 else "plain")]
        wall(stepside,front,rear,y,floor_h,stone if not level else blue,side)
        west_lights = [(u,1.18,.79,2.45,"shade" if (j+level)%4==1 else "plain")
                       for j,u in enumerate((-4.88,-1.33,2.53,4.78)) if level or j in (0,2)]
        wall(west,-rear,-front,y,floor_h,stone if not level else blue,west_lights)
        aft = [(3.38,1.46,.79,2.48,"plain"),(.41,1.08,.87,2.50,"plain")]
        aft += [(-1.61,1.04,0,2.20,"service")] if level==2 else [(-1.63,.89,1.06,2.44,"plain")]
        wall(backwall,-right,-left,y,floor_h,stone if not level else blue,aft)
        for f,a,b in ((stepside,front,rear),(west,-rear,-front),(backwall,-right,-left)):
            if level:
                for dy in (.29,.51,2.89):
                    if level==1 and f==stepside:
                        for lo,hi in ((a,entry_u-.83),(entry_u+.83,b)):
                            trim(lap,f,(lo+hi)/2,y+dy,.012,hi-lo,.030,.039,(0,2))
                    elif level==2 and f==backwall:
                        for lo,hi in ((a,-2.14),(-1.08,b)):
                            trim(lap,f,(lo+hi)/2,y+dy,.012,hi-lo,.030,.039,(0,2))
                    else:
                        trim(lap,f,(a+b)/2,y+dy,.012,b-a,.030,.039,(0,2))
    for x in (left,right):
        for z in (front,rear):
            m.box(pale,(x,floor_h/2,z),(.15,floor_h,.15))
            m.box(cream,(x,(roof_y+floor_h)/2,z),(.15,roof_y-floor_h,.15))
    for x0,x1 in ((left,-2.11),(-.08,right)):
        member(pale,street,(x0+x1)/2,.22,.036,x1-x0,.39,.148)
    for f,a,b in ((street,left,right),(stepside,front,rear),(west,-rear,-front),(backwall,-right,-left)):
        member(pale,f,(a+b)/2,3.14,.056,b-a+.11,.184,.236)
        parts = ((a,entry_u-.83),(entry_u+.83,b)) if f==stepside else ((a,b),)
        for lo,hi in parts:
            trim(bottle,f,(lo+hi)/2,3.265,.042,hi-lo,.073,.205,(0,2))
    m.box(treads,(-1.095,.088,front-.32),(1.85,.176,.66))

    # Deep canted oriels have timber framed openings on all three public faces.
    for cx in bay_centres:
        shape = [(-1.53,.09),(-1.53,-.30),(-.94,-1.24),(.94,-1.24),(1.53,-.30),(1.53,.09)]
        def ring(expand):
            return [(cx+x*(1+expand/1.53),front+z*(1+expand/1.24)) for x,z in shape]
        def belt(mat,low,high,expand):
            m.prism(mat,ring(expand),low,high)
        base = ring(0)
        for u in (-1.09,0,1.09):
            outline = [(front-1.09,2.98),(front-.82,2.95),(front-.72,2.82),
                       (front-.55,2.77),(front-.44,2.53),(front-.23,2.41),(front+.04,2.41)]
            # A sawn ogee knee in the depth of the street-facing cantilever.
            f = frame(cx+u,0,0,1)
            for a,b in zip(outline,outline[1:]):
                u0,h0 = a
                u1,h1 = b
                tile(cream,f,[(u0,h0),(u0,3.14),(u1,3.14),(u1,h1)],.093,-.093,free=True)
            member(ochre,f,front-.17,2.785,0,.37,.73,.208)
        belt(bottle,3.10,3.20,.043)
        belt(cream,3.20,3.32,.132)
        for level in range(1,5):
            y = level*floor_h
            sill,head = y+.71,y+2.75
            belt(sea,y+(.08 if level==1 else 0),sill,.0)
            belt(sea,head,y+floor_h,.0)
            for mat,lo,hi,expand in ((bottle,y+.12,y+.215,.047),(cream,y+.22,y+.288,.083),
                                      (cream,sill-.12,sill-.039,.100),(ivory,head+.11,head+.174,.103)):
                belt(mat,lo,hi,expand)
            for j,(a,b) in enumerate(zip(base,base[1:])):
                dx,dz = b[0]-a[0],b[1]-a[1]
                span = hypot(dx,dz)
                f = frame((a[0]+b[0])/2,(a[1]+b[1])/2,dx,dz)
                if j in (0,4):
                    panel(sea,f,-span/2,span/2,sill,head)
                    continue
                w = span-.21
                for s in (-1,1):
                    panel(sea,f,s*span/2-.058,s*span/2+.058,sill,head,.012,.16)
                sash(f,0,sill,head,w,level==3 and j==(1 if cx<0 else 2),j==2)
                if j==2:
                    # Hand cut lozenges beneath the sashes catch the grazing light.
                    for u in (-.51,.51):
                        tile(bottle,f,[(u-.28,y+.46),(u,y+.59),(u+.28,y+.46),(u,y+.33)],.037,-.002)
                        tile(ochre,f,[(u-.20,y+.46),(u,y+.54),(u+.20,y+.46),(u,y+.38)],.066,.027)
                    if level==4:
                        for u in (-.64,0,.64):
                            tile(cream,f,[(u-.105,head+.28),(u+.105,head+.28),(u+.080,head+.19),
                                         (u,head+.11),(u-.080,head+.19)],.147,.025)
                else:
                    member(cream,f,0,y+.458,.028,span-.34,.058,.081)
            for x,z in base[1:-1]:
                m.box(cream,(x,(sill+head)/2,z),(.133,head-sill+.17,.126))
        for mat,low,high,e in ((bottle,roof_y-.27,roof_y-.14,.065),(ochre,roof_y-.14,roof_y-.08,.103),
                               (cream,roof_y-.08,roof_y+.14,.195),(copper,roof_y+.14,roof_y+.20,.214)):
            belt(mat,low,high,e)
        lower,upper = ring(.214),ring(-.24)
        for i in range(len(lower)):
            a,b = lower[i-1],lower[i]
            c,d = upper[i],upper[i-1]
            m.quad(copper,(b[0],roof_y+.20,b[1]),(a[0],roof_y+.20,a[1]),
                   (d[0],roof_y+.48,d[1]),(c[0],roof_y+.48,c[1]))
        belt(copper,roof_y+.46,roof_y+.49,-.24)

    # A scrolled false front rises behind the two shallow copper bay bonnets.
    span,depth = right-left,rear-front
    cx,cz = (left+right)/2,(front+rear)/2
    m.box(roof,(cx,roof_y+.026,cz),(span+.085,.133,depth+.092))
    for f,a,b in ((street,left,right),(stepside,front,rear),(west,-rear,-front),(backwall,-right,-left)):
        pieces = ((a,near[0]),(near[1],b)) if f==stepside else ((a,b),)
        for lo,hi in pieces:
            if hi-lo < .10:
                continue
            member(blue,f,(lo+hi)/2,roof_y+.32,-.051,hi-lo,.57,.258)
            member(cream,f,(lo+hi)/2,roof_y+.61,.014,hi-lo+.05,.127,.292)
            member(copper,f,(lo+hi)/2,roof_y+.694,.016,hi-lo+.10,.058,.337)
        member(bottle,f,(a+b)/2,roof_y-.045,.057,b-a+.11,.188,.223)
        member(cream,f,(a+b)/2,roof_y+.079,.101,b-a+.18,.115,.294)
    front_centre = (left+right)/2
    crest = [(-2.20,.60),(-2.20,.79),(-1.68,.79),(-1.53,.84),(-1.36,.98),
             (-1.24,1.15),(-.94,1.15),(-.94,1.31),(-.72,1.31),(-.52,1.49),
             (-.27,1.59),(0,1.62),(.27,1.59),(.52,1.49),(.72,1.31),(.94,1.31),
             (.94,1.15),(1.24,1.15),(1.36,.98),(1.53,.84),(1.68,.79),(2.20,.79),(2.20,.60)]
    m.profile(cream,[(front_centre+x,roof_y+h) for x,h in crest],front-.14,front+.16)
    m.profile(sea,[(front_centre+x*.93,roof_y+.59+(h-.60)*.86) for x,h in crest],
              front-.187,front-.126)
    for i in range(7):
        a = pi*(.08+i*.14)
        start = p(street,front_centre+.18*cos(a),roof_y+.76+.14*sin(a),.204)
        end = p(street,front_centre+.65*cos(a),roof_y+.76+.53*sin(a),.204)
        m.beam(ivory,start,end,.067,.048)
    for x in (left+.19,right-.19):
        m.box(cream,(x,roof_y+.48,front),(.39,.92,.39))
        m.box(copper,(x,roof_y+.98,front),(.46,.101,.46))

    # Four public flights climb two storeys. The level rests give each upper
    # threshold a full-width landing and keep the view up the stairs open.
    sx,ex = right,5.28
    sidecentre, stairwidth = (sx+ex)/2,ex-sx
    wallface = frame(ex,0,0,1)
    z = -7.58
    m.box(treads,(sidecentre,.035,z-.23),(stairwidth+.14,.070,.46))
    def stair_block(a,b,h,cut,lip):
        m.box(brick,(sidecentre,(h+cut-.088)/2,(a+b)/2),(stairwidth,h-cut-.088,b-a))
        m.box(treads,(sidecentre,h-.044,(a+b-lip)/2),(stairwidth+.042,.088,b-a+lip))

    def upright(pos,low,high,w):
        x,y,z = pos
        corners = [(x-w/2,z-w/2),(x+w/2,z-w/2),(x+w/2,z+w/2),(x-w/2,z+w/2)]
        for i,(ax,az) in enumerate(corners):
            bx,bz = corners[i-1]
            m.quad(iron,(ax,y+low,az),(bx,y+low,bz),(bx,y+high,bz),(ax,y+high,az))

    def rail(a,b,h,spacing=.90,public=False,first=True,last=True):
        def raised(point,amount):
            return point[0],point[1]+amount,point[2]
        m.beam(iron,raised(a,h),raised(b,h),.055 if public else .046)
        m.beam(iron,raised(a,.22 if public else .50),raised(b,.22 if public else .50),.032)
        count = max(1,ceil(hypot(b[0]-a[0],b[2]-a[2])/spacing))
        for j in range(count+1):
            pos = tuple(v+(w-v)*j/count for v,w in zip(a,b))
            if (j or first) and (j!=count or last):
                upright(pos,0,h,.052 if public else .041)
            if public and j < count:
                for off in (.31,.64):
                    picket = tuple(v+(w-v)*(j+off)/count for v,w in zip(a,b))
                    upright(picket,.22,h,.030)

    curb_x = ex-.115
    for k,rest in enumerate((1.03,2.48,.93,1.24)):
        start,y0 = z,k*1.62
        cut = 2.46 if k>=2 else 0
        for j in range(9):
            y = y0+(j+1)*.18
            stair_block(z,z+.29,y,cut,.023)
            z += .29
        end = z
        level = y0+1.62
        stair_block(z,z+rest,level,2.46 if k>=1 else 0,0)
        rail((curb_x,y0,start),(curb_x,level,end-.12),.96,public=True,first=k==0)
        rail((curb_x,level,end-.12),(curb_x,level,end+rest),.96,public=True,first=False)
        if k==1:
            vault_start = end
        z += rest
    vault_end = z
    # Vault doors sit well behind the masonry face. The radial stones and
    # arched soffits continue into each opening beneath the high stair street.
    panel(brick,wallface,vault_start,vault_end,0,2.46,-.62,stairwidth-.62)
    pier = vault_start
    for u in (.29,3.57,6.83):
        radius,spring = .91,1.18
        panel(brick,wallface,pier,u-radius,0,2.46,0,.62)
        for i in range(10):
            a,b = pi*(i+1)/10,pi*i/10
            pa,pb = (u+radius*cos(a),spring+radius*sin(a)),(u+radius*cos(b),spring+radius*sin(b))
            tile(brick,wallface,[pa,(pa[0],2.46),(pb[0],2.46),pb],0,-.62)
        arch(wallface,u,spring,radius,radius,.14,pale,.057,-.039)
        for s in (-1,1):
            member(pale,wallface,u+s*(radius+.069),spring/2,.017,.14,spring,.075)
        member(bottle,wallface,u,1.02,-.58,1.84,2.04,.075)
        for j in range(5):
            member(iron,wallface,u-.66+j*.33,.99,-.525,.052,1.92,.057)
        member(zinc,wallface,u,.78,-.514,1.65,.056,.065)
        pier = u+radius
    panel(brick,wallface,pier,vault_end,0,2.46,0,.62)
    for u,h in ((1.90,3.44),(5.18,4.92),(8.27,6.12)):
        m.profile(stone,[(ex-.01,.10),(ex+.24,.10),(ex+.137,h-.21),
                         (ex+.137,h),(ex-.01,h)],u-.17,u+.17)
        member(pale,wallface,u,.135,.104,.43,.27,.273)
        member(pale,wallface,u,h-.075,.068,.40,.119,.211)
    # A return at the crest of the public stair reaches the rear service door.
    m.box(iron,(1.72,6.34,(rear+vault_end)/2),(2.24,.14,vault_end-rear))
    m.box(treads,(1.72,6.445,(rear+vault_end)/2),(2.25,.070,vault_end-rear))
    for x in (.77,2.55):
        m.beam(iron,(x,5.64,rear+.025),(x,6.285,vault_end-.08),.109,.145)
    rail((.65,6.48,rear+.04),(.65,6.48,vault_end),.96,public=True)
    rail((.65,6.48,vault_end),(curb_x,6.48,vault_end),.96,public=True,first=False,last=False)
    # A turned cast-iron newel carries the stair name at its foot.
    m.box(pale,(curb_x,.38,-7.55),(.39,.76,.39))
    m.box(cream,(curb_x,.79,-7.55),(.43,.076,.43))
    m.cyl(iron,(curb_x,.98,-7.55),.107,.36,10,.072)
    m.box(bottle,(curb_x,1.19,-7.55),(.63,.28,.086))
    m.sign("SEACLIFF", (curb_x,1.193,-7.599),.56,.117,color="#f7e5bf")
    # The upper entry has its own copper porch hood and two warm wall lanterns.
    m.profile(copper,[(right-.07,6.49),(right+.92,6.24),(right+.92,6.14),(right-.07,6.37)],
              entry_u-1.17,entry_u+1.17)
    for u in (entry_u-1.02,entry_u+1.02):
        m.beam(brass,p(stepside,u,5.80,.05),p(stepside,u,6.20,.81),.074,.095)
        member(bottle,stepside,u,5.18,.094,.14,.27,.25)
        member(opal,stepside,u,5.18,.234,.119,.23,.060)
    # Two distinct stringer lanes let the return flights pass each other.
    escape_left,escape_right = right+.054,right+1.80
    deck_w = escape_right-escape_left
    landings = []
    for k in range(5):
        limits = near if k%2==0 else far
        a,b = limits
        y = (k+1)*floor_h+.58 if k<4 else roof_y+.12
        landings.append((limits,y))
        for x in (escape_left,escape_right):
            m.box(iron,(x,y-.068,(a+b)/2),(.072,.144,b-a+.073))
        for u in (a,b):
            m.box(iron,((escape_left+escape_right)/2,y-.067,u),(deck_w,.143,.073))
            if k:
                m.beam(iron,(right+.006,y-.92,u),(escape_right-.07,y-.127,u),.086,.096)
                member(iron,stepside,u,y-.82,.054,.16,.28,.102)
            elif u==a:
                m.beam(iron,(right+.012,y+1.56,u-.04),(right+1.01,y+.012,u-.04),.054)
                member(iron,stepside,u-.04,y+1.56,.028,.16,.21,.091)
        for j in range(8):
            m.box(zinc,((escape_left+escape_right)/2,y-.021,a+.068+j*(b-a-.136)/7),
                  (deck_w-.061,.042,.078))
        closed = a if k%2==0 else b
        rail((escape_right,y,a),(escape_right,y,b),.96,.29)
        guarded = ((escape_left,right+1.068),(right+1.629,escape_right)) if not k else ((escape_left,escape_right),)
        for xa,xb in guarded:
            rail((xa,y,closed),(xb,y,closed),.96,.30,last=xb!=escape_right)
        if k in (0,4):
            xa,xb = (right+.91,escape_right) if not k else (escape_left,right+.91)
            rail((xa,y,b),(xb,y,b),.96,.3)
    for k,((low,lo),(high,hi)) in enumerate(zip(landings,landings[1:])):
        a,b = (low[1],high[0]) if k%2==0 else (low[0],high[1])
        x = right+(.49 if k%2==0 else 1.37)
        n = 15 if k<3 else 13
        for off in (-.367,.367):
            m.beam(iron,(x+off,lo-.071,a),(x+off,hi-.071,b),.066,.118)
            rail((x+off,lo,a),(x+off,hi,b),.90,.74)
        for j in range(n):
            m.box(zinc,(x,lo+(hi-lo)*(j+1)/n-.026,a+(b-a)*(j+.5)/n),
                  (.75,.052,abs(b-a)/n*.95))
    # The lowest balcony carries a retracted drop ladder and a pulley bracket.
    xlad,zlad = right+1.35,near[0]-.083
    for x in (xlad-.262,xlad+.262):
        m.box(iron,(x,3.93,zlad),(.059,1.82,.067))
        m.beam(iron,(x,4.84,zlad),(x,4.84,zlad+.27),.062)
    for x in (xlad-.205,xlad+.205):
        m.box(zinc,(x,3.824,zlad-.044),(.049,1.66,.054))
    for j in range(7):
        m.box(zinc,(xlad,3.063+j*.275,zlad),(.52,.042,.062))
    m.beam(iron,(escape_right,4.61,zlad+.23),(escape_right,4.82,zlad-.17),.064)
    m.box(iron,(escape_right,4.22,zlad-.17),(.12,.52,.11))

    # The rooftop washhouse has high opening lights, a sloping metal roof and
    # a shared drying rack in the lee of its side wall.
    wx0,wx1,wz0,wz1 = -4.18,-.82,1.62,5.67
    base = roof_y+.095
    eaves,high = base+2.35,base+2.85
    wf,ws = frame(0,wz0),frame(wx1,0,0,1)
    m.profile(sea,[(wx0,base),(wx1,base),(wx1,eaves),(wx0,high)],wz0,wz1)
    m.profile(copper,[(wx0-.19,high+.11),(wx1+.19,eaves+.047),
                      (wx1+.19,eaves-.072),(wx0-.19,high-.009)],wz0-.20,wz1+.20)
    for j in range(7):
        u = wz0-.13+j*(wz1-wz0+.26)/6
        m.beam(zinc,(wx0-.18,high+.117,u),(wx1+.18,eaves+.054,u),.044,.040)
    for j in range(3):
        x = wx0+.67+1.01*j
        member(bottle,wf,x,base+1.63,.042,.89,1.08,.132)
        pane(sky,wf,x-.377,x+.377,base+1.18,base+2.08,.115)
        member(cream,wf,x,base+1.74,.139,.78,.045,.052)
        member(cream,wf,x,base+1.086,.088,1.00,.104,.235)
    member(cream,ws,3.08,base+1.10,.044,1.15,2.20,.129)
    member(walnut,ws,3.08,base+1.069,.113,1.00,2.094,.067)
    pane(sky,ws,2.70,3.46,base+1.14,base+1.95,.153)
    member(brass,ws,3.43,base+.97,.171,.096,.039,.08)
    m.box(brick,(-3.59,roof_y+1.31,6.32),(.73,2.63,.81))
    m.box(pale,(-3.59,roof_y+2.64,6.32),(.87,.158,.94))
    for u in (6.14,6.50):
        m.cyl(stone,(-3.59,roof_y+2.86,u),.149,.38,12,.126)
        m.cyl(roof,(-3.59,roof_y+3.057,u),.087,.018,12)
    line_y = base+1.91
    for x in (-.52,2.23):
        m.cyl(iron,(x,base+.99,2.40),.046,1.98,10)
        m.box(iron,(x,line_y,2.40),(.069,.077,1.34))
    for z in (1.80,3.00):
        m.beam(zinc,(-.52,line_y,z),(2.23,line_y,z),.023)
    for a,b,z,length,mat in ((-.36,.52,1.80,.87,linen),(.72,1.40,1.80,.65,coral),
                              (.19,1.36,3.00,1.09,linen)):
        folds = [0,.072,-.021,.096,.029]
        for j in range(4):
            x0,x1 = a+(b-a)*j/4,a+(b-a)*(j+1)/4
            quad = [(x0,line_y,z),(x1,line_y,z),(x1+.03,line_y-length+.18*folds[j+1],z+.08+folds[j+1]),
                    (x0+.03,line_y-length+.18*folds[j],z+.08+folds[j])]
            m.quad(mat,*quad)
            m.quad(mat,*reversed(quad))
        for x in (a+.04,b-.04):
            m.box(ochre,(x,line_y+.006,z),(.041,.107,.041))
