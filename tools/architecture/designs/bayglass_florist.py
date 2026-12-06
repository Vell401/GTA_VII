"""Bayglass, a cut-flower shop in a bow-fronted iron conservatory."""

from math import cos, pi, radians, sin, tau


TITLE = "Цветочная лавка Bayglass"
CATEGORY = "Магазин"


def build(m):
    iron = m.mat("Bottle green cast iron", "#28433f", .46, .38)
    sage = m.mat("Celadon glazing bars", "#82a89c", .43, .28)
    teal = m.mat("Holly green enamel", "#256c60", .37, .13)
    copper = m.mat("Old copper", "#ae8252", .43, .54)
    verdigris = m.mat("Patinated copper sheets", "#72968a", .57, .41)
    brass = m.mat("Waxed brass", "#c79c53", .34, .58)
    stone = m.mat("Shell aggregate sill", "#c8b49b", .80, finish="concrete")
    floor = m.mat("Warm terrazzo", "#dcc6a6", .70, finish="concrete")
    buff = m.mat("Buttercream weatherboards", "#eddaac", .77, finish="wood")
    pine = m.mat("Oiled bench cypress", "#ba8860", .71, finish="wood")
    red = m.mat("Copper red ceramic", "#ae634c", .68)
    clear = m.mat("Low iron shop glass", "#c6e8df", .17, alpha=.13)
    roof_glass = m.mat("Blue horticultural glass", "#92c9cc", .23, alpha=.38)
    sea_glass = m.mat("Seafoam crown glass", "#8abeb0", .24, alpha=.42)
    amber = m.mat("Honey flashed glass", "#e7bb72", .25, alpha=.69)
    jade = m.mat("Peacock flashed glass", "#529b98", .24, alpha=.66)
    rose = m.mat("Rose flashed glass", "#d19686", .22, alpha=.62)
    steel = m.mat("Galvanized flower buckets", "#a9b9b2", .44, .48)
    soil = m.mat("Dark potting compost", "#534b38", .95)
    dark_leaf = m.mat("Myrtle green foliage", "#3b7052", .66)
    leaf = m.mat("Avocado green foliage", "#719448", .67)
    new_leaf = m.mat("Fresh chartreuse foliage", "#a1b966", .62)
    blue_leaf = m.mat("Powder blue agave", "#76a9a0", .76)
    poppy = m.mat("California poppy petals", "#f3a043", .59)
    coral = m.mat("Coral poppy petals", "#e77a6b", .57)
    ivory = m.mat("Calla lily spathes", "#fff1cd", .60)
    gold = m.mat("Golden pollen", "#e4b453", .59)
    kraft = m.mat("Bouquet wrapping paper", "#d7ac77", .85)
    cx, half = 1.65, 4.75
    west, east = cx-half, cx+half
    spring, back = 3.36, 4.40

    def rod(mat, a, b, width, depth=None):
        m.beam(mat, a, b, width, depth)

    def front(x):
        return -4.94 + .87 * max(0, abs(x-cx)-1.26) / (half-1.26)

    main_outline = [(west, front(west)), (cx-1.26, front(cx)), (cx+1.26, front(cx)),
                    (east, front(east)), (east, back), (west, back)]
    m.prism(stone, main_outline, 0, .13)
    m.prism(floor, main_outline, .13, .17)
    m.box(stone, (-5.13,.075,.16), (4.11,.15,7.36))
    m.box(floor, (-5.13,.16,.16), (4.07,.04,7.32))
    for x in (cx-.80, cx+.80):
        m.box(red, (x,.174,-.11), (.055,.008,8.48))

    # Each glazed bay stands on separately moulded cast-iron panels.
    def window(a, b, *, opaque_back=False):
        ax, az = a
        bx, bz = b
        length = ((bx-ax)**2+(bz-az)**2)**.5
        nx,nz = (bz-az)/length,(ax-bx)/length
        def at(t, y, offset=0):
            return (ax+(bx-ax)*t+nx*offset, y, az+(bz-az)*t+nz*offset)
        def spanning(mat, height, barb, depth):
            rod(mat, (ax,height,az), (bx,height,bz), depth, barb)
        floor_line = 1.09 if opaque_back else .63
        spanning(iron, (.17+floor_line)/2, floor_line-.17, .15)
        spanning(sage, floor_line, .065, .20)
        spanning(iron, .235, .084, .19)
        for u in (.25, .75):
            for h in (.33, floor_line-.092):
                rod(teal, at(u-.20,h,.080), at(u+.20,h,.080), .038, .034)
            for t in (u-.20, u+.20):
                rod(teal, at(t,.33,.080), at(t,floor_line-.092,.080), .038)
        spanning(iron, 2.78, .090, .12)
        spanning(iron, spring-.04, .135, .18)
        m.quad(clear, (ax,floor_line,az), (ax,spring,az), (bx,spring,bz), (bx,floor_line,bz))
        for t in (0, .5):
            x, z = ax+(bx-ax)*t, az+(bz-az)*t
            width = .115 if t == 0 else .050
            rod(iron if t == 0 else sage, (x,floor_line,z), (x,spring,z), width)
        for t in (.25, .75):
            x, z = ax+(bx-ax)*t, az+(bz-az)*t
            rod(sage, (x,2.79,z), (x,spring,z), .038)

    def front_window(x0, x1):
        window((x0,front(x0)), (x1,front(x1)))
    front_window(west, cx-1.26)
    front_window(cx+1.26, east)
    stations = [-4.07,-2.38,-.69,1.00,2.70,back]
    for i, (z0, z1) in enumerate(zip(stations, stations[1:])):
        window((east,z0), (east,z1))
        if i in (0,4):
            window((west,z1), (west,z0))
        else:
            m.box(iron, (west,3.29,(z0+z1)/2), (.14,.14,z1-z0+.04))
    for i in range(4):
        x = east-i*half/2
        window((x,back), (x-half/2,back), opaque_back=True)
    for x in (east, west):
        for z in (front(x), back):
            m.box(iron,(x,1.75,z),(.15,3.17,.15))
            m.box(sage,(x,.39,z),(.22,.45,.22))
            m.box(copper,(x,3.25,z),(.22,.065,.22))
        m.box(iron,(x,spring-.015,(stations[0]+back)/2),(.225,.14,back-stations[0]+.12))
        m.box(verdigris,(x,spring+.044,(stations[0]+back)/2),(.25,.054,back-stations[0]+.20))

    # The lower chord and each ray follow the springing of the bowed shopfront.
    section = [(-4.75,0),(-4.02,1.40),(-2.66,2.36),(-1.32,2.90),(0,3.12),
               (1.32,2.90),(2.66,2.36),(4.02,1.40),(4.75,0)]
    def fan(j, t, rear):
        x, y = section[j]
        z = back if rear else front(cx+x*t) - .19*(1-t)*t*min(1,y)
        return cx+x*t, spring+y*t, z

    for rear in (False, True):
        for j in range(len(section)-1):
            if rear:
                m.tri(sea_glass, fan(j,0,rear), fan(j+1,1,rear), fan(j,1,rear))
            else:
                m.tri((jade,amber,rose,amber)[j%4], fan(j,0,rear), fan(j,.24,rear), fan(j+1,.24,rear))
                for t0,t1,mat in ((.24,.77,roof_glass),(.77,.91,(jade,amber,sea_glass,rose)[min(j,7-j)]),
                                  (.91,1,sea_glass)):
                    m.quad(mat, fan(j,t0,rear), fan(j,t1,rear), fan(j+1,t1,rear), fan(j+1,t0,rear))
                for t,mat,w in ((.24,brass,.050),(.77,iron,.059),(.91,brass,.040)):
                    rod(mat, fan(j,t,rear), fan(j+1,t,rear), w)
            rod(iron, fan(j,1,rear), fan(j+1,1,rear), .15)
            if not rear:
                p,q = fan(j,1,rear),fan(j+1,1,rear)
                rod(sage, (p[0],p[1]+.045,p[2]-.033), (q[0],q[1]+.045,q[2]-.033), .080)
        for j in range(len(section)):
            levels = (0,1) if rear else (0,.24,.77,.91,1)
            for a,b in zip(levels,levels[1:]):
                rod(iron if rear or j%2 == 0 else copper, fan(j,a,rear), fan(j,b,rear), .071 if not rear else .057)

    # A vent replaces its roof pane. Both timber props reach the lifted sash from the fixed purlin.
    vents = {(6,1):34, (6,3):26, (1,2):30}
    def roof_point(j, k):
        x,y = section[j]
        return (cx+x, spring+y, front(cx+x) if k == 0 else stations[k])

    for j in range(len(section)):
        rod(sage, roof_point(j,0), roof_point(j,5), .082)
    for k in range(1,len(stations)-1):
        for j in range(len(section)-1):
            rod(iron, roof_point(j,k), roof_point(j+1,k), .088, .13)
    for j in range(len(section)-1):
        for k in range(len(stations)-1):
            p,q,r,s = roof_point(j,k),roof_point(j+1,k),roof_point(j+1,k+1),roof_point(j,k+1)
            if (j,k) in vents:
                if q[1] > p[1]:
                    p,q,r,s = q,p,s,r
                angle = radians(vents[j,k]) * (1 if q[0] > p[0] else -1)
                dx,dy = q[0]-p[0],q[1]-p[1]
                raised_x = p[0]+dx*cos(angle)-dy*sin(angle)
                raised_y = p[1]+dx*sin(angle)+dy*cos(angle)
                for t in (.18,.82):
                    z = q[2]+t*(r[2]-q[2])
                    rod(copper, (q[0],q[1]-.02,z), (raised_x,raised_y-.015,z), .049)
                    m.box(brass,(p[0],p[1]+.023,z),(.14,.095,.15))
                q,r = (raised_x,raised_y,q[2]),(raised_x,raised_y,r[2])
                for a,b in ((p,q),(q,r),(r,s),(s,p)):
                    rod(sage,a,b,.084,.093)
            m.quad(roof_glass if (j+k)%3 else sea_glass,p,s,r,q)
            a = tuple((u+v)/2 for u,v in zip(p,s))
            b = tuple((u+v)/2 for u,v in zip(q,r))
            rod(sage,a,b,.038,.049)

    crest = spring + section[4][1]
    rod(verdigris,(cx,crest+.035,front(cx)-.13),(cx,crest+.035,back+.12),.20,.12)
    # The cresting is a row of pierced ogives with terminals at the two gables.
    for i in range(8):
        z = -4.69+i*1.12
        for d in (-1,1):
            rod(iron,(cx,crest+.087,z+d*.52),(cx,crest+.25,z+d*.17),.042)
            rod(iron,(cx,crest+.25,z+d*.17),(cx,crest+.39,z),.041)
        rod(sage,(cx,crest+.095,z),(cx,crest+.42,z),.044)
    for z in (front(cx)-.08,back+.06):
        m.cyl(copper,(cx,crest+.17,z),.13,.26,10,top_radius=.070)
        m.cyl(brass,(cx,crest+.41,z),.115,.22,8,top_radius=.040)
        m.cyl(iron,(cx,crest+.62,z),.065,.23,8,top_radius=.002)

    # The entry sits under the projecting fan. One leaf swings back into the recess.
    door_z = -4.18
    for side in (-1,1):
        x = cx+side*1.26
        m.box(iron,(x,1.76,-4.55),(.12,3.17,.80))
        m.box(teal,(x-side*.070,.52,-4.57),(.045,.65,.66))
        m.box(sage,(x,3.27,-4.59),(.19,.13,.86))
    m.box(verdigris,(cx,2.56,-4.56),(2.57,.14,.86))
    m.box(iron,(cx,2.96,-4.95),(2.94,.76,.19))
    m.box(brass,(cx,3.31,-4.96),(3.04,.045,.23))
    m.box(brass,(cx,2.60,-4.96),(3.04,.055,.23))
    m.sign("BAYGLASS",(cx,3.055,-5.052),2.65,.395,color="#fff0c7")
    m.sign("F L O R I S T",(cx,2.735,-5.053),1.50,.158,color="#e4bc7d")
    m.box(stone,(cx,.115,-5.06),(2.64,.13,.46))
    m.box(brass,(cx,.182,door_z),(2.51,.021,.15))
    for a,b in (((cx-1.18,door_z),(cx-.01,door_z)),
                ((cx+1.18,door_z),(cx+.89,door_z+1.13))):
        ax,az = a
        bx,bz = b
        for x,z in (a,b):
            rod(iron,(x,.19,z),(x,2.52,z),.089,.095)
        for h,bar in ((.42,.46),(.69,.070),(2.43,.13)):
            rod(teal if h < .6 else iron,(ax,h,az),(bx,h,bz),.094,bar)
        m.quad(clear,(ax,.69,az),(ax,2.42,az),(bx,2.42,bz),(bx,.69,bz))
        x,z = bx*.84+ax*.16, bz*.84+az*.16
        length = ((bx-ax)**2+(bz-az)**2)**.5
        dx,dz = (bz-az)*.085/length,(ax-bx)*.085/length
        for y in (1.04,1.33):
            rod(brass,(x,y,z),(x+dx,y,z+dz),.036)
        rod(brass,(x+dx,1.04,z+dz),(x+dx,1.33,z+dz),.049)

    # The attached wrapping room has a public sales hatch and a separate delivery door.
    outer, join, zf, zb = -7.13,west,-3.46,3.77
    wc = (outer+join)/2
    m.box(buff,(wc,.56,zf),(join-outer,.76,.17))
    m.box(buff,(wc,2.88,zf),(join-outer,.36,.17))
    for x in (outer+.13,join-.13):
        m.box(buff,(x,1.80,zf),(.27,2.08,.22))
    m.box(pine,(wc,.99,zf),(3.86,.13,.44))
    m.quad(clear,(outer+.25,1.02,zf+.05),(outer+.25,2.75,zf+.05),
           (join-.25,2.75,zf+.05),(join-.25,1.02,zf+.05))
    for x in (outer+.25,wc,join-.25):
        m.box(teal,(x,1.86,zf),(.081,1.76,.12))
    m.box(teal,(wc,2.42,zf),(3.66,.071,.12))
    m.box(teal,(wc,2.905,zf-.094),(3.85,.32,.060))
    m.sign("CUT FLOWERS",(wc,2.91,zf-.13),2.78,.235,color="#fff1d2")
    for x in (wc-1.03,wc,wc+1.03):
        m.box(sage,(x,.59,zf-.091),(.88,.51,.035))
        m.box(teal,(x,.59,zf-.116),(.75,.38,.035))
    m.box(buff,(wc,1.52,zb),(join-outer,2.68,.21))
    for a,b in ((zf,1.10),(2.32,zb)):
        m.box(buff,(outer,1.59,(a+b)/2),(.19,2.83,b-a))
        for h in (.52,.84,1.16,1.48,1.80,2.12,2.44,2.76):
            m.box(buff,(outer-.09,h,(a+b)/2),(.055,.058,b-a-.03))
    m.box(buff,(outer,2.80,1.71),(.19,.46,1.24))
    m.box(teal,(outer+.067,1.34,1.71),(.072,2.32,1.17))
    m.box(iron,(outer+.021,1.75,1.71),(.030,.68,.78))
    m.box(brass,(outer-.035,1.10,1.31),(.110,.22,.043))
    for z in (zf+.06,zb-.06):
        m.box(teal,(outer,1.60,z),(.22,2.86,.15))
    # Sloped copper roof has a real soffit, front fascia, seams and flashing against the glasshouse.
    xa,xb,ya,yb = outer-.17,join+.02,3.04,3.57
    za,ze = zf-.22,zb+.18
    m.profile(verdigris,[(xa,ya-.13),(xb,yb-.13),(xb,yb),(xa,ya)],za,ze)
    m.profile(buff,[(outer,2.85),(join,2.85),(join,yb-.13),(outer,ya-.12)],zf-.07,zf+.08)
    m.profile(buff,[(outer,2.85),(join,2.85),(join,yb-.13),(outer,ya-.12)],zb-.08,zb+.07)
    for i in range(10):
        z = za+.10+i*(ze-za-.20)/9
        rod(verdigris,(xa,ya+.022,z),(xb,yb+.022,z),.040,.060)
    for z in (za,ze):
        rod(copper,(xa,ya-.035,z),(xb,yb-.035,z),.082,.14)
    rod(iron,(xa,ya-.045,za),(xa,ya-.045,ze),.14,.12)

    # A two-sided poppy emblem marks the corner for pedestrians on the long glazed side.
    sx,sy,sz = east+.64,2.83,-4.025
    rod(iron,(east,3.40,sz),(sx+.35,3.40,sz),.066)
    rod(iron,(east,3.00,sz),(sx+.17,3.40,sz),.051)
    for dx in (-.17,.17):
        rod(brass,(sx+dx,3.16,sz),(sx+dx,3.40,sz),.034)
    for mat,rx,ry,depth in ((brass,.395,.435,.071),(teal,.354,.394,.087)):
        oval = [(sx+rx*cos(tau*j/20),sy+ry*sin(tau*j/20)) for j in range(20)]
        m.profile(mat,oval,sz-depth/2,sz+depth/2)
    for mat,outline in ((ivory,[(-.021,-.245),(.018,-.255),(.030,.055),(-.013,.051)]),
                        (ivory,[(-.006,-.17),(-.13,-.12),(-.21,-.055),(-.10,-.064),(.01,-.12)]),
                        (poppy,[(-.004,-.027),(-.13,.052),(-.225,.21),(-.080,.17),(0,.064),
                                (.065,.198),(.22,.25),(.16,.095),(.055,-.005)]),
                        (gold,[(-.043,.08),(-.072,.19),(0,.27),(.055,.20),(.025,.10)])):
        m.profile(mat,[(sx+dx,sy+dy) for dx,dy in outline],sz-.047,sz+.047)

    # Nursery stock sits on two-level timber benches. The folded, two-sided blades carry their own silhouettes.
    def bench(x,z,w,d,top):
        for i in range(4):
            m.box(pine,(x,top-.036,z+d*((i+.5)/4-.5)),(w,.072,d/4-.014))
        for dx in (-w*.40,w*.40):
            m.box(iron,(x+dx,top-.11,z),(.068,.095,d))
            for dz in (-d*.36,d*.36):
                m.box(iron,(x+dx,(top+.10)/2,z+dz),(.068,top-.22,.068))
        m.box(teal,(x,.33,z),(w-.21,.063,.078))

    def vessel(x,y,z,r,h,mat):
        m.cyl(mat,(x,y+h*.47,z),r*.72,h*.94,10,top_radius=r)
        m.cyl(mat,(x,y+h*.96,z),r*1.06,h*.11,10)
        rim = [(x+r*.89*cos(i*tau/10),y+h*1.02,z+r*.89*sin(i*tau/10)) for i in range(10)]
        for i in range(10):
            m.tri(soil,(x,y+h*1.02,z),rim[i],rim[i-1])

    def blade(start, angle, reach, lift, w, arch, color, shade):
        x,y,z = start
        co,si = cos(angle),sin(angle)
        xx,yy,zz = x+co*reach*.52,y+lift*.56+arch,z+si*reach*.52
        a = (xx-si*w,yy,zz+co*w)
        b = (xx+si*w,yy,zz-co*w)
        ridge = (xx,yy+w*.42,zz)
        tip = (x+co*reach,y+lift,z+si*reach)
        for mat,pts in ((color,(start,a,ridge)),(color,(ridge,a,tip)),
                        (shade,(start,ridge,b)),(shade,(ridge,tip,b))):
            m.tri(mat,*pts)
            m.tri(shade,*reversed(pts))

    def plant(x,y,z,size,kind,seed):
        r,h = size*.25,size*.36
        vessel(x,y,z,r,h,red if seed%3 else teal)
        for n in range(9 if kind == "agave" else 7):
            a = seed*.71+n*2.40
            rhythm = .5+.5*sin(seed+1.74*n)
            base = (x,y+h,z)
            if kind == "agave":
                blade(base,a,size*(.21+.28*rhythm),size*(.56-.34*rhythm),
                      size*.078,size*.095,blue_leaf,sage)
            else:
                stalk = size*(.26+.53*rhythm)
                b = (x+size*.22*cos(a),y+h+stalk,z+size*.22*sin(a))
                rod(dark_leaf,base,b,max(.013,size*.024))
                blade(b,a,size*(.34+.20*rhythm),size*(.35-.32*rhythm),
                      size*(.087+.035*rhythm),size*.145,leaf if n%3 else new_leaf,dark_leaf)

    def flower_bucket(x,y,z,kind,seed):
        vessel(x,y,z,.225,.40,steel if seed%3 else teal)
        for i in range(6):
            a = i*2.40+seed*.74
            spread = .055+.20*(i/5)**.58
            h = .48+.26*(.5+.5*sin(i*1.8+seed))
            sx,sz = x+spread*cos(a),z+spread*sin(a)
            sy = y+.40+h
            rod(dark_leaf,(x+.035*cos(a),y+.40,z+.035*sin(a)),(sx,sy,sz),.020)
            blade((.48*x+.52*sx,y+.40+h*.46,.48*z+.52*sz),a+.52,.16,.17,.036,.027,leaf,dark_leaf)
            if kind == "calla":
                cup = []
                for j in range(9):
                    t = tau*j/9
                    cresting = ((1+cos(t-a))*.5)**4
                    cup.append((sx+.091*cos(t),sy+.085+.12*cresting,sz+.091*sin(t)))
                for j in range(9):
                    m.tri(ivory,(sx,sy-.035,sz),cup[j],cup[j-1])
                    m.tri(ivory,(sx,sy-.035,sz),cup[j-1],cup[j])
                rod(gold,(sx,sy,sz),(sx+.014*cos(a),sy+.16,sz+.014*sin(a)),.028)
            else:
                petal = poppy if kind == "gold" else coral
                for j in range(4):
                    t = a+j*pi/2
                    co,si = cos(t),sin(t)
                    p,q = (sx+.085*co-.058*si,sy+.067,sz+.085*si+.058*co), (sx+.085*co+.058*si,sy+.067,sz+.085*si-.058*co)
                    tip = (sx+.12*co,sy+.090,sz+.12*si)
                    for tri in (((sx,sy,sz),p,tip),((sx,sy,sz),tip,q)):
                        m.tri(petal,*tri)
                        m.tri(petal,*reversed(tri))
                m.cyl(gold,(sx,sy+.038,sz),.027,.066,6,top_radius=.039)

    for row,(x,kinds) in enumerate(((-1.32,("coral","calla","gold")),(4.56,("gold","coral","calla")))):
        bench(x,-3.49,2.62,.65,.67)
        bench(x,-2.54,2.62,.70,1.04)
        for i,kind in enumerate(kinds):
            flower_bucket(x+(i-1)*.84,.67,-3.48,kind,2+row*3+i)
            plant(x+(i-1)*.85,1.04,-2.52,.70+.09*(i%2),"agave" if (i+row)%2 else "paddle",4+row*3+i)
    for i,z in enumerate((-.56,1.47)):
        bench(5.58,z,1.20,1.38,.83)
        for j in range(2):
            plant(5.58,.83,z+(j-.5)*.69,.75+.12*j,"paddle" if (i+j)%2 else "agave",11+2*i+j)
    bench(.90,3.57,6.12,.86,.98)
    for i in range(5):
        plant(-1.54+i*1.21,.98,3.60,.69+.13*(i%3),"agave" if i%2 else "paddle",17+i)
    m.box(buff,(-1.01,1.97,4.20),(3.45,1.84,.13))
    for y in (1.36,2.18):
        m.box(pine,(-1.01,y,4.04),(3.38,.074,.30))
        for i,mat in enumerate((kraft,ivory,kraft,ivory,kraft)):
            x = -2.13+i*.55
            m.box(mat,(x,y+.20,4.064),(.34,.32,.052))
            m.box(teal if i%2 else red,(x,y+.23,4.033),(.24,.105,.012))
    m.sign("SEED LIBRARY",(-1.01,2.73,4.127),2.42,.19,color="#376156")
    for x,z,size,seed in ((3.87,2.79,1.64,22),(-1.48,.21,1.53,25)):
        plant(x,.18,z,size,"paddle",seed)

    # The hanging stock fills the space between the crown and the benches without crossing the entrance.
    for x,z,base,seed in ((4.31,1.00,2.42,31),(-1.01,-.69,2.54,34)):
        vessel(x,base,z,.29,.26,copper)
        for j in range(3):
            a = j*tau/3+.30
            rod(iron,(x+.28*cos(a),base+.24,z+.28*sin(a)),(x,base+.80,z),.020)
        rod(iron,(x,base+.80,z),(x,spring+2.36,z),.020)
        for j in range(12):
            a = j*2.40+seed
            blade((x,base+.245,z),a,.29+.12*sin(j)**2,-.18-.19*cos(j*1.7)**2,
                  .065,.21,leaf if j%3 else new_leaf,dark_leaf)

    # A till, packing paper and ribbon spools sit behind the florist's service hatch.
    m.box(teal,(wc,.58,-2.47),(3.19,.82,.77))
    m.box(pine,(wc,1.045,-2.47),(3.31,.13,.89))
    m.box(iron,(wc-.68,1.17,-2.45),(.51,.12,.43))
    m.box(teal,(wc-.69,1.335,-2.47),(.39,.22,.24))
    m.box(iron,(wc-.69,1.37,-2.60),(.28,.11,.022))
    for j in range(3):
        x = wc+.36+j*.29
        h = .36+.11*(j%2)
        m.cyl(kraft if j%2 == 0 else ivory,(x,1.11+h/2,-2.35),.095,h,9)
        m.cyl(soil,(x,1.115+h,-2.35),.046,.012,9)
    for h in (1.05,1.72,2.35):
        m.box(pine,(wc,h,3.43),(3.36,.096,.48))
        for j,mat in enumerate((teal,coral,kraft,ivory,red)):
            x = wc-1.18+.53*j
            m.cyl(mat,(x,h+.205,3.42),.137,.30,9)
            for dy in (.071,.356):
                m.cyl(kraft,(x,h+dy,3.42),.16,.037,9)
    for x in (outer+.46,join-.46):
        m.box(teal,(x,1.38,3.55),(.088,2.42,.16))
    pipe_z = 3.88
    rod(verdigris,(east+.07,.38,pipe_z),(east+.07,3.36,pipe_z),.10)
    rod(verdigris,(east+.07,.38,pipe_z),(east+.21,.23,pipe_z),.10)
    for h in (.72,2.52):
        m.box(iron,(east+.074,h,pipe_z),(.15,.054,.17))
