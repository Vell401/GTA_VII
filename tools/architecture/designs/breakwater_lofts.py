"""Coastal lofts built within a bonded warehouse and its lower dispatch wing."""
from math import asin, ceil, cos, pi, sin, sqrt


TITLE = "Лофты Breakwater"
CATEGORY = "Жильё"


def build(m):
    brick = m.mat("Salt red warehouse brick", "#ae6753", .89, finish="brick")
    dark_brick = m.mat("Repaired oxblood brick", "#965345", .90, finish="brick")
    fired = m.mat("Russet arch brick", "#ab6752", .85)
    dark_fired = m.mat("Overfired arch brick", "#935746", .87)
    coping = m.mat("Sandstone caps and sills", "#c3ae93", .87, finish="concrete")
    stone = m.mat("Board cast wharf concrete", "#a9a39a", .89, finish="concrete")
    iron = m.mat("Tarred gallery iron", "#354241", .59, .39)
    green = m.mat("Glazed bottle green steel", "#486b62", .48, .32)
    zinc = m.mat("Seamed harbour zinc", "#6d8283", .50, .40)
    seam = m.mat("Bright zinc hems", "#96a6a0", .48, .44)
    patina = m.mat("Verdigris entry fascia", "#497a70", .55, .28)
    brass = m.mat("Warm oxidized brass", "#c49860", .47, .44)
    dark_glass = m.mat("Harbour blue grey glazing", "#607d83", .23, .28)
    sky = m.mat("Sky coloured transoms", "#92aaaa", .28, .23)
    clear = m.mat("Clear restored loading sash", "#a8ceca", .17, .05, alpha=.19)
    oak = m.mat("Waxed old growth fir", "#a1754c", .73, finish="wood")
    teak = m.mat("Weathered terrace timber", "#ab8e70", .80, finish="wood")
    lime = m.mat("Warm limewashed reveals", "#ded3bb", .88, finish="plaster")
    tile = m.mat("Ochre tile and terracotta", "#b5734d", .79)
    shade = m.mat("Linen canvas", "#dbbd8c", .93)
    moss = m.mat("Sea green upholstery", "#668678", .87)
    sage = m.mat("Blue agave", "#7d9986", .85)
    leaf = m.mat("Sage leaf folds", "#587364", .88)
    glow = m.mat("Opal porch and pendant glass", "#ffe4b2", .39, emission=.48)

    west, joint, east = -15.20, 3.70, 14.55
    front, annex_front, rear = -7.55, -6.32, 7.55
    ground, first, second, eave = .36, 4.36, 8.14, 11.94
    mid = (west + joint) / 2
    street = (0, front, 1, 0)
    lobby = (0, annex_front, 1, 0)
    quay = (0, rear, -1, 0)
    alley = (west, 0, 0, -1)
    east_end = (east, 0, 0, 1)
    high_end = (joint, 0, 0, 1)

    # Each elevation has a horizontal coordinate and an outward depth.
    def p(f, u, y, d):
        x, z, tx, tz = f
        return x + tx*u + tz*d, y, z + tz*u - tx*d

    def panel(mat, f, a, b, low, high, inner, outer):
        m.box(mat, p(f, (a+b)/2, (low+high)/2, (inner+outer)/2),
              (b-a, high-low, outer-inner), 90 if f[3] else 0)

    def rod(mat, f, a, b, width, depth=None):
        m.beam(mat, p(f, *a), p(f, *b), width, depth)

    def arc(u, width, spring, rise, t):
        radius = (width*width/4 + rise*rise)/(2*rise)
        angle = asin(width/(2*radius)) * t
        return u + radius*sin(angle), spring + rise - radius*(1-cos(angle))

    def wedge(f, mat, points, inner, outer):
        a = [p(f, u, y, inner) for u, y in points]
        b = [p(f, u, y, outer) for u, y in points]
        m.quad(mat, *reversed(b))
        for i in range(4):
            j = (i+1) % 4
            m.quad(mat, b[i], b[j], a[j], a[i])

    def arch_head(f, u, w, spring, rise, top, mat):
        count = 11 if w > 3 else 7
        r = (w*w/4 + rise*rise)/(2*rise)
        cy = spring+rise-r
        dress = .25 if w > 3 else .19
        for j in range(count):
            t0, t1 = 2*j/count-1, 2*(j+1)/count-1
            a, b = arc(u,w,spring,rise,t0), arc(u,w,spring,rise,t1)
            a_top, b_top = (a[0],top), (b[0],top)
            points = (a, b, b_top, a_top)
            m.quad(mat, *(p(f, *point, 0) for point in reversed(points)))
            m.quad(mat, *(p(f, *point, -.48) for point in points))
            m.quad(mat, p(f,*a,0), p(f,*b,0), p(f,*b,-.48), p(f,*a,-.48))
            a, b = arc(u,w,spring,rise,t0+.0026), arc(u,w,spring,rise,t1-.0026)
            def radial(point):
                return (u+(point[0]-u)*(1+dress/r), cy+(point[1]-cy)*(1+dress/r))
            wedge(f, dark_fired if j % 4 == 1 else fired, (a,b,radial(b),radial(a)), -.055, .074)

    def wall(f, a, b, low, high, holes, mat=brick):
        cursor = a
        for u,w,sill,spring,rise in holes:
            left, right = u-w/2, u+w/2
            panel(mat,f,cursor,left,low,high,-.48,0)
            if sill > low+.001:
                panel(mat,f,left,right,low,sill,-.48,0)
            if rise:
                arch_head(f,u,w,spring,rise,high,mat)
            else:
                panel(mat,f,left,right,spring,high,-.48,0)
            cursor = right
        panel(mat,f,cursor,b,low,high,-.48,0)

    def window(f, hole, d=-.29, cols=3, transparent=False, door=False):
        u,w,sill,spring,rise = hole
        a, b = u-w/2, u+w/2
        bar = spring - (.54 if spring-sill > 1.65 else .39)
        def pane(mat, low, high):
            m.quad(mat,p(f,a,low,d),p(f,a,high,d),p(f,b,high,d),p(f,b,low,d))
        def muntin(mat, left, right, low, high, depth, sides):
            # The rear meets the glass and the ends terminate in a jamb or rail.
            corners = ((left,low),(right,low),(right,high),(left,high))
            outer = [p(f,x,y,d+depth) for x,y in corners]
            m.quad(mat,*reversed(outer))
            for i in sides:
                j = (i+1)%4
                m.quad(mat,outer[i],outer[j],p(f,*corners[j],d),p(f,*corners[i],d))
        pane(clear if transparent else dark_glass, sill, bar)
        pane(clear if transparent else sky, bar, spring)
        if rise:
            for j in range(10):
                v = arc(u,w,spring,rise,j/5-1)
                q = arc(u,w,spring,rise,(j+1)/5-1)
                m.tri(sky,p(f,u,spring,d),p(f,*v,d),p(f,*q,d))
        for j in range(cols+1):
            x = a+.034+(w-.068)*j/cols
            height = spring
            if rise:
                radius = (w*w/4+rise*rise)/(2*rise)
                height += rise-radius+sqrt(radius*radius-(x-u)**2)
            muntin(iron,x-.033,x+.033,sill,height,.093,(1,3))
        for y in (sill+.030, bar, spring-.030):
            muntin(green,a,b,y-.030,y+.030,.098,(0,2))
        if door:
            handle = a+w/cols-.13
            panel(brass,f,handle-.022,handle+.022,sill+.83,sill+1.16,d+.093,d+.166)
        else:
            panel(coping,f,a-.085,b+.085,sill-.105,sill+.012,d-.03,.146)

    def rail(f, a, b, floor, d):
        panel(iron,f,a-.034,b+.034,floor+.995,floor+1.065,d-.042,d+.042)
        for k in range(1,6):
            y = floor+.163*k
            panel(green,f,a,b,y-.016,y+.016,d-.013,d+.013)
        count = max(1,ceil((b-a)/1.70))
        for k in range(count+1):
            u = a+(b-a)*k/count
            panel(iron,f,u-.033,u+.033,floor,floor+1.005,d-.034,d+.034)

    def rail_end(f, u, floor, start, end):
        x,_,z = p(f,u,0,0)
        rail((x,z,f[3],-f[2]), start,end,floor,0)

    def urn(x, y, z, s, phase=0):
        m.cyl(tile,(x,y+.225*s,z),.255*s,.45*s,12,.34*s)
        m.cyl(tile,(x,y+.458*s,z),.365*s,.082*s,12)
        m.cyl(leaf,(x,y+.502*s,z),.303*s,.015*s,12)
        for j in range(10):
            t = phase+j*2.400
            dx, dz = cos(t), sin(t)
            length = (.40+.066*(j%3))*s
            h = (.38+.12*((j+1)%3))*s
            root = (x,y+.499*s,z)
            ridge = (x+dx*length*.55,root[1]+h*.60,z+dz*length*.55)
            edge = (.074*s*dz, -.058*s, -.074*s*dx)
            l = tuple(ridge[k]+edge[k] for k in range(3))
            r = (ridge[0]-edge[0],ridge[1]+edge[1],ridge[2]-edge[2])
            tip = (x+dx*length,root[1]+h,z+dz*length)
            for mat, a,b,c in ((sage,root,l,ridge),(sage,l,tip,ridge),
                                (leaf,root,ridge,r),(leaf,ridge,tip,r)):
                # Both the upturned and the underside of a leaf show from the quay.
                m.tri(mat,a,b,c)
                m.tri(leaf,c,b,a)

    def loggia(f, hole, depth, variant):
        u,w,sill,spring,rise = hole
        a,b = u-w/2,u+w/2
        for x in (a,b):
            panel(dark_brick,f,x-.075,x+.075,sill,spring+rise+.10,-depth-.12,-.45)
        panel(teak,f,a-.08,b+.08,sill-.085,sill+.035,-depth-.16,.19)
        panel(oak,f,a-.04,b+.04,spring+rise+.045,spring+rise+.17,-depth-.16,-.45)
        panel(lime,f,a-.07,b+.07,sill,spring+rise+.16,-depth-.22,-depth-.12)
        center = u + (.31 if variant % 2 else -.31)
        window(f,(center,2.24,sill+.048,sill+2.45,0),-depth+.016,2,door=True)
        edge = a+.46 if variant % 2 else b-.46
        for j in range(5):
            x = edge+(j-2)*.116
            panel(oak,f,x-.041,x+.041,sill+.055,sill+2.60,-depth-.113,-depth+.05)
        rail(f,a+.085,b-.085,sill+.035,.131)
        x,y,z = p(f,edge,sill+.035,-.66)
        urn(x,y,z,.69 if variant % 2 else .85,variant)

    def living_room(f, hole, kitchen=False):
        u,w,sill,spring,rise = hole
        a,b = u-w/2,u+w/2
        for x in (a,b):
            panel(lime,f,x-.09,x+.09,ground,first,-3.04,-.48)
        panel(teak,f,a-.06,b+.06,ground-.024,ground+.036,-3.13,-.29)
        panel(lime,f,a-.06,b+.06,ground,first,-3.17,-3.05)
        panel(oak,f,a-.04,b+.04,first-.22,first-.08,-3.10,-.44)
        if kitchen:
            panel(green,f,a+.21,b-.52,ground+.04,ground+.88,-3.04,-2.43)
            panel(coping,f,a+.16,b-.47,ground+.87,ground+.966,-3.06,-2.37)
            panel(oak,f,a+.19,u+.21,ground+1.80,ground+1.89,-3.06,-2.69)
            for j,mat in enumerate((sky,tile,lime)):
                px,py,pz = p(f,a+.43+.37*j,ground+2.04,-2.86)
                m.cyl(mat,(px,py,pz),.095,.28,10,.126 if j==1 else .095)
            panel(oak,f,u+.29,b-.29,ground+1.34,ground+1.43,-1.69,-.91)
            for x in (u+.44,b-.44):
                panel(iron,f,x-.035,x+.035,ground+.035,ground+1.34,-1.34,-1.27)
        else:
            for x in (a+.24,u+.18):
                panel(oak,f,x-.065,x+.065,ground+.045,ground+2.26,-3.04,-2.68)
            for j in range(4):
                y = ground+.35+j*.59
                panel(oak,f,a+.21,u+.23,y,y+.075,-3.04,-2.66)
                for k,mat in enumerate((moss,shade,tile,iron)):
                    x = a+.39+k*.21
                    panel(mat,f,x,x+.134,y+.078,y+.34+.065*((j+k)%3),-2.95,-2.70)
            panel(oak,f,u+.16,b-.20,ground+.12,ground+.43,-2.64,-1.70)
            panel(moss,f,u+.12,b-.15,ground+.43,ground+.62,-2.67,-1.65)
            panel(moss,f,u+.15,b-.17,ground+.62,ground+1.04,-2.67,-2.50)
        px,_,pz = p(f,u+.48,0,-1.77)
        m.cyl(iron,(px,first-.55,pz),.019,.77,8)
        m.cyl(brass,(px,first-1.04,pz),.30,.24,16,.077)
        m.cyl(glow,(px,first-1.171,pz),.251,.048,16)
        window(f,hole,-.32,4,transparent=True)

    # The high packing range retains a three-bay street elevation. The central
    # hoist stack has been cut back to private outdoor rooms on both upper floors.
    panel(stone,street,west-.048,joint+.025,0,ground,-(rear-front)-.015,.034)
    panel(stone,lobby,joint,east+.045,0,ground,-(rear-annex_front)-.033,.036)
    centres = [west+3.15,mid,joint-3.15]
    ground_holes = [(x,4.22 if i!=1 else 4.42,ground+.29 if i!=1 else ground,
                     2.91 if i!=1 else 3.10,.66) for i,x in enumerate(centres)]
    wall(street,west,joint,ground,first,ground_holes)
    living_room(street,ground_holes[0])
    living_room(street,ground_holes[2],True)
    loggia(street,ground_holes[1],2.08,0)
    for level,(floor,top) in enumerate(((first,second),(second,eave)),1):
        openings = []
        for i,x in enumerate(centres):
            if i==1:
                opening = (x,4.53,floor,floor+2.85,.56 if level==2 else 0)
                openings.append(opening)
                loggia(street,opening,1.77 if level==1 else 1.92,level)
                if level==1:
                    panel(iron,street,x-2.42,x+2.42,floor+2.83,floor+3.04,-.46,.12)
                    panel(green,street,x-2.47,x+2.47,floor+3.02,floor+3.09,-.46,.17)
            else:
                for offset in (-1.18,1.18):
                    opening = (x+offset,1.77,floor+.67,floor+2.61,.39)
                    openings.append(opening)
                    window(street,opening,cols=2)
        wall(street,west,joint,floor,top,openings)
    for x in (west+.28,mid-3.15,mid+3.15,joint-.28):
        panel(dark_brick,street,x-.23,x+.23,ground,eave-.15,-.08,.14)
        panel(coping,street,x-.29,x+.29,ground,ground+.27,-.11,.20)
        panel(fired,street,x-.31,x+.31,eave-.31,eave-.14,-.12,.205)
    for x in (west+.4,mid-3.15,mid+3.15,joint-.4):
        for y in (first+.19,second+.21):
            panel(iron,street,x-.116,x+.116,y-.116,y+.116,.139,.174)
            panel(brass,street,x-.034,x+.034,y-.034,y+.034,.172,.210)

    # A short length of riveted track and one parked timber leaf survive below
    # the lifting beam. The inner apartment is visible right through the opening.
    panel(iron,street,mid-3.02,mid+2.37,3.98,4.076,-.025,.195)
    panel(green,street,mid-3.03,mid-1.74,ground+.125,3.69,.105,.201)
    for j in range(7):
        x = mid-2.94+j*.182
        panel(patina,street,x-.022,x+.022,ground+.16,3.64,.201,.232)
    rod(iron,street,(mid-2.93,ground+.25,.235),(mid-1.85,3.54,.235),.068)
    for x in (mid-2.88,mid-1.9):
        panel(iron,street,x-.039,x+.039,3.64,4.11,.202,.253)
    panel(stone,street,west+.06,joint-.06,0,.165,-.01,.70)

    # The modern entrance occupies the smaller, set-back dispatch range.
    entry = (6.38,4.11,ground,3.63,0)
    corner = (11.76,3.86,ground+.40,2.97,.61)
    wall(lobby,joint,east,ground,first,[entry,corner])
    window(lobby,corner,cols=4)
    a,b = entry[0]-entry[1]/2,entry[0]+entry[1]/2
    for x in (a,b):
        panel(oak,lobby,x-.066,x+.067,ground,3.65,-1.25,-.46)
    panel(teak,lobby,a-.07,b+.07,3.62,3.73,-1.26,-.46)
    panel(lime,lobby,a-.07,b+.07,ground,3.67,-1.42,-1.29)
    window(lobby,(6.24,2.71,ground+.025,3.10,0),-1.24,3,door=True)
    panel(iron,lobby,b-.52,b-.31,ground+1.10,ground+1.43,-1.285,-1.208)
    panel(brass,lobby,b-.502,b-.326,ground+1.22,ground+1.36,-1.207,-1.193)
    for inside,outside,height in ((-1.25,1.50,.36),(1.50,1.77,.24),(1.77,2.04,.12)):
        panel(stone,lobby,a-.23,b+.06,0,height,inside,outside)
    m.profile(stone,[(b+.06,.0),(13.20,.0),(13.20,.028),(b+.06,.36)],annex_front-1.47,annex_front-.42)
    panel(green,lobby,a-.37,b+.32,3.18,3.45,-.03,1.74)
    panel(patina,lobby,a-.40,b+.35,3.32,3.65,1.64,1.81)
    panel(oak,lobby,a-.27,b+.22,3.14,3.205,-.015,1.63)
    for x in (a+.20,b-.21):
        rod(iron,lobby,(x,3.49,1.61),(x,4.09,.025),.051)
        panel(glow,lobby,x-.18,x+.18,3.118,3.15,.42,.56)
    m.sign("BREAKWATER",p(lobby,entry[0],3.485,1.823),4.13,.263,color="#f7e8c9")
    landing = (6.44,3.53,first+.63,first+2.60,.40)
    cut = (11.66,4.02,first,first+2.79,0)
    wall(lobby,joint,east,first,second,[landing,cut])
    window(lobby,landing,cols=4)
    loggia(lobby,cut,1.44,3)
    panel(coping,lobby,cut[0]-2.12,cut[0]+2.12,first+2.77,first+2.99,-.48,.13)
    for x in (joint+.19,9.12,east-.20):
        panel(dark_brick,lobby,x-.18,x+.18,ground,second-.06,-.075,.095)

    # Genuine apertures on both returns, including the dispatch door opening
    # onto the common roof terrace from the old top floor.
    for floor,top in ((ground,first),(first,second),(second,eave)):
        holes = [(z,2.59,floor+.80,floor+2.74,0) for z in (-4.65,.03,4.70)]
        wall(alley,-rear+.48,-front-.48,floor,top,holes)
        for h in holes:
            window(alley,h,cols=3)
            panel(dark_fired,alley,h[0]-1.43,h[0]+1.43,h[3],h[3]+.19,-.18,.075)
        if floor != second:
            panel(brick,high_end,front+.48,annex_front+.04,floor,top,-.48,0)
    roof_door = (-2.96,2.25,second+.053,second+2.62,0)
    top_sash = (.98,2.08,second+.73,second+2.62,.35)
    wall(high_end,front+.48,rear-.48,second,eave,[roof_door,top_sash])
    window(high_end,roof_door,cols=2,door=True)
    window(high_end,top_sash,cols=2)
    for floor,top in ((ground,first),(first,second)):
        holes = [(z,2.42,floor+.80,floor+2.64,.39 if i==1 else 0)
                 for i,z in enumerate((-3.83,.63,5.04))]
        wall(east_end,annex_front+.48,rear-.48,floor,top,holes)
        for h in holes:
            window(east_end,h,cols=3)
            if not h[4]:
                panel(dark_fired,east_end,h[0]-1.34,h[0]+1.34,h[3],h[3]+.19,-.22,.079)

    # Original back doors now open onto galleries. Straight stair flights stand
    # just outside the walkways so a resident can pass behind either flight.
    for level,(floor,top) in enumerate(((ground,first),(first,second),(second,eave))):
        bays = []
        for i,u in enumerate((-centres[2],-mid,-centres[0])):
            width = (3.21,3.76,2.65)[i]
            door = i!=2 and level!=0
            h = (u,width,floor+.018 if door else floor+.65,
                 floor+2.71, .44 if i==1 else 0)
            bays.append(h)
            window(quay,h,cols=3,door=door)
        wall(quay,-joint,-west,floor,top,bays)
        if level<2:
            back_annex = [(-11.89,2.92,floor+.68,floor+2.65,0),
                          (-6.89,2.16,floor+.027 if not level else floor+.68,floor+2.62,0)]
            wall(quay,-east,-joint,floor,top,back_annex)
            for i,h in enumerate(back_annex):
                window(quay,h,cols=2,door=i==1 and not level)
    panel(stone,quay,-8.12,-5.72,0,.17,-.015,.77)
    panel(stone,quay,-8.12,-5.72,.17,ground+.021,-.015,.43)
    gallery_a, stair_a, stair_b = -2.31,7.23,12.94
    panel(stone,quay,stair_b-.23,stair_b+1.32,0,ground,-.01,2.81)
    panel(stone,quay,stair_b+1.32,stair_b+1.72,0,.18,.13,1.31)
    for floor,lower,outer_end in ((first,ground,14.15),(second,first,7.27)):
        panel(iron,quay,gallery_a,outer_end,floor-.197,floor-.048,-.07,1.40)
        panel(teak,quay,gallery_a,outer_end,floor-.049,floor+.025,-.03,1.38)
        panel(green,quay,gallery_a-.028,outer_end+.015,floor-.25,floor-.085,1.32,1.44)
        rail(quay,gallery_a+.05,stair_a-1.17,floor+.025,1.355)
        for u in (gallery_a+.05,outer_end-.04):
            rail_end(quay,u,floor+.025,.02,1.355)
        if floor==first:
            rail(quay,stair_a+.045,stair_b-.040,floor+.025,1.355)
        for x in (gallery_a+.19,.84,3.88,7.05) + ((10.15,13.61) if floor==first else ()):
            rod(iron,quay,(x,floor-1.03,.026),(x,floor-.20,1.34),.097,.12)
            panel(iron,quay,x-.104,x+.104,floor-1.13,floor-.78,.013,.081)
        for y,u in ((floor,stair_a),(lower,stair_b)):
            low,high = (u,u+1.16) if u==stair_b else (u-1.16,u)
            panel(iron,quay,low,high,y-.12,y+.025,1.33,2.70)
            rail(quay,low+.02,high-.02,y+.025,2.65)
            rail_end(quay,high-.02 if u==stair_b else low+.02,y+.025,1.355,2.65)
        risers = round((floor-lower)/.17)
        run = (stair_b-stair_a)/risers
        for j in range(risers):
            u = stair_a+j*run
            y = floor+(lower-floor)*(j+1)/risers
            panel(green,quay,u,u+run+.018,y-.064,y,1.48,2.66)
        for d in (1.49,2.65):
            rod(iron,quay,(stair_a,floor-.115,d),(stair_b,lower-.115,d),.095,.21)
            for h in (.48,1.06):
                rod(green,quay,(stair_a,floor+h,d),(stair_b,lower+h,d),.054)
            for j in range(5):
                u = stair_a+(stair_b-stair_a)*j/4
                y = floor+(lower-floor)*j/4
                panel(iron,quay,u-.027,u+.027,y-.074,y+1.06,d-.027,d+.027)

    # A low zinc roof splits around the raised glazed monitor. The stepped
    # street gable carries the original bonded-store lettering and hoist.
    peak = eave+2.16
    monitor_half, monitor_start, monitor_end = 2.43,-5.67,6.18
    foot = peak-(peak-eave)*monitor_half/(joint+.13-mid)
    for z0,z1 in ((front,front+.48),(rear-.48,rear)):
        m.profile(brick,[(west,eave),(joint,eave),(mid,peak)],z0,z1)
    full_pitch = [(west-.13,eave-.038),(mid,peak-.038),(joint+.13,eave-.038),
                  (joint+.13,eave+.134),(mid,peak+.137),(west-.13,eave+.134)]
    for z0,z1 in ((front-.20,monitor_start),(monitor_end,rear+.19)):
        m.profile(zinc,full_pitch,z0,z1)
    for x,inner in ((west-.13,mid-monitor_half),(joint+.13,mid+monitor_half)):
        m.profile(zinc,[(x,eave-.038),(inner,foot-.038),(inner,foot+.136),(x,eave+.134)],
                  monitor_start,monitor_end)
    for j in range(10):
        z = front+.12+j*(rear-front-.24)/9
        for x,inner in ((west-.12,mid-monitor_half),(joint+.12,mid+monitor_half)):
            end = (inner,foot+.157,z) if monitor_start<z<monitor_end else (mid,peak+.157,z)
            m.beam(seam,(x,eave+.157,z),end,.045,.055)
    for x in (west-.13,joint+.13):
        m.box(green,(x,eave+.005,0),(.14,.20,rear-front+.44))
    for mat,f,lo,hi in ((dark_brick,alley,-rear+.36,-front-.36),(dark_brick,high_end,front+.36,rear-.36)):
        panel(mat,f,lo,hi,eave-.30,eave-.15,-.27,.086)
    cap = [(mid-3.36,eave-.05),(mid+3.36,eave-.05),(mid+3.36,eave+1.40),
           (mid+2.60,eave+1.40),(mid+2.60,eave+2.02),(mid+1.68,eave+2.02),
           (mid+1.68,eave+2.64),(mid-1.68,eave+2.64),(mid-1.68,eave+2.02),
           (mid-2.60,eave+2.02),(mid-2.60,eave+1.40),(mid-3.36,eave+1.40)]
    m.profile(dark_brick,cap,front-.285,front+.13)
    for a,b,h in ((-3.41,-2.59,1.40),(-2.66,-1.67,2.02),(-1.75,1.75,2.64),
                  (1.67,2.66,2.02),(2.59,3.41,1.40)):
        panel(coping,street,mid+a,mid+b,eave+h-.025,eave+h+.116,-.16,.35)
    m.sign("BONDED STORES",p(street,mid,eave+.86,.294),5.88,.57,color="#e1c29f")
    m.sign("04",p(street,mid,eave+1.90,.296),1.25,.78,color="#dcbd98")
    for h in (eave-.33,eave-.08):
        panel(iron,street,mid-.123,mid+.123,h-.055,h+.055,-.26,1.48)
    panel(green,street,mid-.041,mid+.041,eave-.33,eave-.08,-.24,1.48)
    for side in (-1,1):
        rod(iron,street,(mid+side*.79,eave+.37,.30),(mid,eave-.12,1.38),.052)
    wheel = [(mid+.154*cos(j*pi/8),eave-.55+.154*sin(j*pi/8)) for j in range(16)]
    m.profile(iron,wheel,front-1.38,front-1.26)
    panel(iron,street,mid-.039,mid+.039,eave-.53,eave-.30,1.21,1.41)

    head = foot+1.49
    for sign in (-1,1):
        x = mid+sign*monitor_half
        side = (x,0,0,sign)
        a,b = sorted((monitor_start*sign,monitor_end*sign))
        panel(green,side,a,b,foot-.035,foot+.22,-.13,.07)
        for j in range(7):
            p0,p1 = a+(b-a)*j/7,a+(b-a)*(j+1)/7
            panel(sky if j%4 else dark_glass,side,p0,p1,foot+.205,head+.02,-.102,-.043)
        for j in range(8):
            u = a+(b-a)*j/7
            panel(green,side,u-.043,u+.043,foot+.184,head+.065,-.076,.029)
        panel(green,side,a,b,foot+.71,foot+.765,-.066,.034)
        panel(iron,side,a-.08,b+.08,head-.054,head+.084,-.15,.102)
    for z,sgn in ((monitor_start,1),(monitor_end,-1)):
        z0,z1 = sorted((z,z+sgn*.14))
        m.profile(green,[(mid-monitor_half,head),(mid+monitor_half,head),(mid,head+.78)],z0,z1)
        pane = (0,z,sgn,0)
        a,b = mid*sgn-monitor_half,mid*sgn+monitor_half
        panel(green,pane,a,b,foot-.023,foot+.24,-.14,.032)
        panel(sky,pane,a,b,foot+.239,head-.069,-.111,-.037)
        panel(iron,pane,a-.038,b+.038,head-.091,head+.036,-.148,.067)
        for k in range(4):
            u = a+.041+(b-a-.082)*k/3
            panel(green,pane,u-.043,u+.043,foot+.223,head-.051,-.090,.035)
        for direction in (-1,1):
            rod(seam,pane,(mid*sgn,head+.53,.047),(mid*sgn+direction*1.17,head-.01,.047),.060)
    m.profile(zinc,[(mid-2.63,head-.02),(mid,head+.77),(mid+2.63,head-.02),
                    (mid+2.63,head+.13),(mid,head+.92),(mid-2.63,head+.13)],
              monitor_start-.18,monitor_end+.18)
    m.box(seam,(mid,head+.91,(monitor_start+monitor_end)/2),(.18,.10,monitor_end-monitor_start+.43))

    # Timber decking, a stair pavilion and pergola occupy the lower roof.
    deck = second+.057
    panel(stone,lobby,joint,east,second-.16,second+.013,annex_front-rear,.045)
    panel(teak,lobby,joint+.09,east-.17,second+.013,deck,annex_front-rear+.16,-.16)
    for f,a,b in ((lobby,joint,east),(east_end,annex_front+.16,rear-.16),(quay,-east,-joint)):
        panel(brick,f,a,b,second-.033,second+.43,-.29,.028)
        panel(coping,f,a-.025,b+.025,second+.424,second+.528,-.33,.075)
        rail(f,a+.10,b-.10,deck,-.18)
    for z in (-5.35,-3.97,-2.61,-1.23,.14,1.51,2.88,4.25,5.62,6.99):
        m.box(oak,(9.12,deck+.004,z),(10.39,.012,.019))
    for f,u,top,bottom in ((alley,6.07,eave+.025,.22),(high_end,-5.64,eave+.025,deck+.12),
                           (east_end,3.05,second+.205,.22)):
        panel(green,f,u-.157,u+.157,top-.24,top,.036,.254)
        rod(zinc,f,(u,top-.23,.155),(u,top-.49,.106),.108)
        rod(zinc,f,(u,top-.49,.106),(u,bottom+.14,.106),.108)
        rod(zinc,f,(u,bottom+.14,.106),(u,bottom,.27),.108)
        for j in range(1,ceil((top-bottom)/2.81)):
            y = bottom+j*2.65
            panel(iron,f,u-.08,u+.08,y-.031,y+.031,.021,.176)
    pavilion = (0,1.86,1,0)
    pavilion_side = (8.88,0,0,1)
    roofline = deck+2.76
    door = (6.61,2.15,deck+.028,deck+2.38,0)
    wall(pavilion,joint,8.88,deck,roofline,[door],mat=patina)
    window(pavilion,door,cols=2,door=True)
    wall(pavilion_side,2.34,7.00,deck,roofline,[(4.83,2.57,deck+.74,deck+2.40,0)],mat=patina)
    window(pavilion_side,(4.83,2.57,deck+.74,deck+2.40,0),cols=3)
    panel(patina,quay,-8.88,-joint,deck,roofline,-.60,-.34)
    for x in (4.11,4.41,4.71,8.12,8.42,8.72):
        panel(green,pavilion,x-.028,x+.028,deck+.02,roofline-.06,.010,.073)
    panel(iron,pavilion,joint-.02,9.08,roofline-.09,roofline+.11,-5.48,.23)
    panel(seam,pavilion,joint-.012,9.095,roofline+.108,roofline+.17,-5.51,.25)
    for x in (9.50,13.36):
        for z in (-1.61,3.32):
            m.box(iron,(x,deck+1.22,z),(.125,2.44,.125))
        m.box(oak,(x,deck+2.47,.85),(.16,.23,5.41))
    for j in range(10):
        z = -1.78+j*.58
        m.box(teak,(11.43,deck+2.652,z),(4.34,.175,.094))
    for x in (10.03,12.82):
        m.box(iron,(x,deck+.222,1.87),(.35,.443,.57))
    m.box(oak,(11.43,deck+.48,1.87),(3.36,.15,.68))
    m.box(moss,(11.43,deck+.61,1.87),(3.19,.13,.61))
    for x,z,s in ((12.96,-4.73,1.40),(12.13,-4.42,.84),(9.82,2.88,.82)):
        urn(x,deck+.007,z,s,x)
