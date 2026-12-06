"""A Californio courtyard homestead with a wagon zaguán and a shaded summer kitchen."""
from math import atan2, ceil, cos, degrees, hypot, pi, radians, sin, tau


TITLE = "Дом Morada"
CATEGORY = "Жильё"


def build(m):
    adobe = m.mat("Morada straw lime", "#e0bd93", .90, finish="plaster")
    cocina = m.mat("Apricot kitchen limewash", "#d4a47b", .91, finish="plaster")
    reveal = m.mat("Buff trowelled reveals", "#e9cda6", .85, finish="plaster")
    base = m.mat("Earth splash coat", "#b68765", .93, finish="plaster")
    gravel = m.mat("Decomposed granite", "#bba78b", .96, finish="concrete")
    soil = m.mat("Dry planting earth", "#a48d70", .96, finish="concrete")
    stone = m.mat("Warm sandstone", "#c5a783", .87, finish="concrete")
    paving = [m.mat("Quarry paving " + str(i), c, .89, finish="concrete")
              for i, c in enumerate(("#c29876", "#cfa685", "#bb916f"))]
    wood = m.mat("Dark adzed timber", "#654535", .81, finish="wood")
    gate = m.mat("Oiled gate cedar", "#996449", .74, finish="wood")
    cane = m.mat("Sun bleached willow", "#b28a5c", .84, finish="wood")
    cane_dark = m.mat("Willow bark", "#96714e", .87, finish="wood")
    shutter = m.mat("Mineral green shutters", "#4b756a", .78, finish="wood")
    shutter_edge = m.mat("Faded green battens", "#729082", .76, finish="wood")
    glass = m.mat("Bottle green sash glass", "#698784", .26, .21)
    glass_sky = m.mat("Reflected sky in upper panes", "#91aaa2", .25, .17)
    iron = m.mat("Blackened hardware", "#48463d", .62, .40)
    dark = m.mat("Fired throat shadow", "#504740", .96)
    tile_bed = m.mat("Umber tile channels", "#985b44", .90)
    clays = [m.mat("Mission tile " + str(i), c, .83)
             for i, c in enumerate(("#b66f50", "#bb7855", "#a9674c", "#b17253"))]
    olive = m.mat("Prickly pear skin", "#798965", .84)
    olive_edge = m.mat("Prickly pear edge", "#647a60", .85)
    sage = m.mat("Blue agave", "#648a82", .82)
    sage_light = m.mat("Waxy agave folds", "#92a99a", .79)
    terra = m.mat("Olla iron slip", "#a45f46", .78)
    gold = m.mat("Ochre glazed pottery", "#cb9157", .48)
    lamp = m.mat("Mica lantern", "#e9bd7a", .48, emission=.22)

    def face(x, z, tx, tz):
        return x, z, tx, tz, degrees(atan2(-tz, tx))

    def at(f, u, y, d):
        x, z, tx, tz, _ = f
        return x + tx*u + tz*d, y, z + tz*u - tx*d

    def trim(mat, f, u, y, d, w, h, depth):
        m.box(mat, at(f, u, y, d), (w, h, depth), f[4])

    def wall(f, a, b, top, gaps, mat=adobe, thick=.55):
        def segment(lo, hi, y0, y1):
            if hi-lo < .001 or y1-y0 < .001:
                return
            for bot, cap, coat in ((y0, min(.36, y1), base), (max(.36, y0), y1, mat)):
                if cap > bot:
                    trim(coat, f, (lo+hi)/2, (bot+cap)/2, -thick/2, hi-lo, cap-bot, thick)
        edge = a
        for u, w, sill, head in sorted(gaps):
            lo, hi = u-w/2, u+w/2
            segment(edge, lo, 0, top)
            segment(lo, hi, 0, sill)
            segment(lo, hi, head, top)
            edge = hi
        segment(edge, b, 0, top)

    def jambs(f, u, w, sill, head, door=False):
        l, r = u-w/2, u+w/2
        outer = [(l,sill),(l,head),(r,head),(r,sill)]
        s = 0 if door else .072
        inner = [(l+.09,sill+s),(l+.09,head-.07),(r-.09,head-.07),(r-.09,sill+s)]
        for i in range(4):
            j = (i+1) % 4
            m.quad(reveal if i != 3 else stone, at(f,*outer[i],.001), at(f,*outer[j],.001),
                   at(f,*inner[j],-.34), at(f,*inner[i],-.34))
        return l+.09, r-.09, sill+s, head-.07

    def leaf(f, hinge, sill, w, h, side, angle, d, massive=False):
        # A hinged leaf may lie against the outside wall or fold into the passage.
        c, s = cos(radians(angle)), sin(radians(angle))
        ax, az = f[2]*side*c+f[3]*s, f[3]*side*c-f[2]*s
        yaw = degrees(atan2(-az, ax))

        def pt(t, y, n):
            return at(f, hinge+side*(c*t-s*n), y, d+s*t+c*n)

        def board(mat, t, y, n, width, height, depth):
            m.box(mat, pt(t,y,n), (width,height,depth), yaw)

        body, brace = (gate, wood) if massive else (shutter, shutter_edge)
        n = 7 if massive else 3
        depth = .101 if massive else .073
        for i in range(n):
            board(body, (i+.5)*w/n, sill+h/2, 0, w/n-.007, h, depth)
        rail = .129 if massive else .086
        for y in (sill+h*.19, sill+h*.81):
            board(brace,w/2,y,depth*.56,w-.040,rail,.046)
            board(iron,w*.14,y,depth*.56+.032,w*.27,rail*.44,.027)
        m.beam(brace,pt(.075,sill+h*.20,depth*.66),pt(w-.072,sill+h*.80,depth*.66),
               .082 if massive else .049,.037)
        if massive:
            for t in (w*.30,w*.72):
                for y in (sill+.37,sill+h*.50,sill+h-.36):
                    board(iron,t,y,-.062,.051,.051,.034)
            for y in (sill+.89,sill+1.09):
                board(iron,w-.14,y,.095,.044,.045,.112)
            board(iron,w-.14,sill+.99,.151,.044,.235,.040)

    def window(f, spec, swings=(14, 24), grille=False):
        u, w, sill, head = spec
        l, r, b, t = jambs(f,*spec)
        trim(wood,f,u,sill-.034,-.047,w+.16,.094,.27)
        if grille:
            for j in range(1,5):
                trim(wood,f,l+j*(r-l)/5,(t+b)/2,-.31,.048,t-b,.069)
        else:
            mid = b+(t-b)*.57
            trim(glass,f,u,(b+mid)/2,-.38,r-l,mid-b,.052)
            trim(glass_sky,f,u,(mid+t)/2,-.38,r-l,t-mid,.052)
            trim(shutter,f,u,(b+t)/2,-.308,.054,t-b,.067)
            trim(shutter,f,u,mid,-.305,r-l,.055,.074)
        for x in (l, r):
            trim(wood,f,x,(b+t)/2,-.316,.081,t-b+.09,.099)
        for y in (b, t):
            trim(wood,f,u,y,-.314,r-l+.086,.076,.098)
        if swings:
            for side, angle in zip((-1,1),swings):
                leaf(f,u+side*(w/2+.033),sill+.031,w*.47,head-sill-.064,side,angle,.081)

    def door(f, spec):
        u, w, sill, head = spec
        l, r, b, t = jambs(f,*spec,door=True)
        trim(wood,f,u,(b+t)/2,-.373,r-l+.02,t-b+.03,.084)
        for i in range(6):
            trim(gate,f,l+(i+.5)*(r-l)/6,(b+t)/2,-.314,(r-l)/6-.014,t-b-.05,.055)
        for x in (l, r):
            trim(wood,f,x,(b+t)/2,-.274,.082,t-b+.055,.118)
        trim(wood,f,u,t,-.268,r-l+.11,.11,.13)
        for y in (b+.26,t-.27):
            trim(wood,f,u,y,-.256,r-l-.075,.095,.060)
        trim(iron,f,r-.16,b+1.04,-.219,.085,.192,.088)

    def battered(f, u, levels, material, buried=.085):
        # The clipped corners and changing pitch leave a soft shoulder on the oblique sun side.
        rings = []
        for y, half, nose in levels:
            cut = min(.145,half*.30,nose*.24)
            profile = [(-half,-buried),(half,-buried),(half,nose-cut),
                       (half-cut,nose),(-half+cut,nose),(-half,nose-cut)]
            rings.append([at(f,u+q,y,d) for q,d in profile])
        for j, (low, high) in enumerate(zip(rings,rings[1:])):
            for i in range(len(low)):
                k = (i+1) % len(low)
                m.quad(base if levels[j+1][0] <= .36 else material,low[i],low[k],high[k],high[i])
        for i in range(1,len(rings[-1])-1):
            m.tri(material,rings[-1][0],rings[-1][i],rings[-1][i+1])

    west, east, front, inside = -8.12, 3.62, -5.08, -1.54
    frontwall, gardenwall = face(0,front,1,0), face(0,inside,-1,0)
    eastwall, westwall = face(east,0,0,1), face(west,0,0,-1)
    front_windows = [(-6.08,1.22,1.01,2.38),(-3.34,1.10,1.06,2.41)]
    entry, exit_ = (1.27,3.34,0,2.82), (-1.20,3.48,0,2.86)
    garden_door, garden_win = (3.02,1.13,.185,2.52),(6.38,1.22,1.04,2.39)
    west_win, grille = (3.23,.99,1.08,2.33),(-3.33,1.03,1.14,2.13)
    wall(frontwall,west,east,3.34,front_windows+[entry])
    wall(gardenwall,-east,-west,3.34,[exit_,garden_door,garden_win])
    wall(eastwall,front+.55,inside-.55,3.34,[grille])
    wall(westwall,-inside+.55,-front-.55,3.34,[west_win])
    m.box(adobe,(-.762,1.64,(front+inside)/2),(.48,3.28,inside-front-1.10))
    m.box(base,((west-.522)/2,.094,(front+inside)/2),(-.522-west,.188,inside-front))
    for spec, swings in zip(front_windows,((16,56),(27,9))):
        window(frontwall,spec,swings)
    window(westwall,west_win,(31,12))
    window(gardenwall,garden_win,(17,40))
    window(eastwall,grille,swings=None,grille=True)
    door(gardenwall,garden_door)

    def lintel(f, u, w, y):
        for d in (-.43,-.14):
            trim(wood,f,u,y+.066,d,w+.52,.198,.264)
        trim(gate,f,u,y+.102,.003,w+.60,.110,.080)

    lintel(frontwall,entry[0],entry[1],entry[3])
    lintel(gardenwall,exit_[0],exit_[1],exit_[3])
    for side in (-1,1):
        leaf(frontwall,entry[0]+side*(entry[1]/2-.069),.143,1.55,2.57,-side,
             -83 if side < 0 else -79,-.245,True)
    # Open rafters and the timber soffit run right through to daylight at the court.
    m.box(gate,(1.27,3.105,(front+inside)/2),(3.68,.22,inside-front-.85))
    for z in (-4.47,-3.69,-2.91,-2.13):
        m.box(wood,(1.25,2.945,z),(3.68,.17,.164))
    for f,u,h,wide in ((frontwall,-7.72,2.46,.44),(frontwall,-1.29,2.48,.46),
                       (eastwall,-4.40,2.31,.44),(gardenwall,7.63,2.05,.38)):
        battered(f,u,[(.008,wide,.79),(.34,wide-.02,.72),(1.45,wide-.095,.46),
                      (h-.24,wide-.16,.19),(h,wide-.18,.065)],adobe)

    kx0, kx1, kz0, kz1 = -2.35, 7.61, 2.45, 5.73
    south, north = face(0,kz0,1,0), face(0,kz1,-1,0)
    right, left = face(kx1,0,0,1), face(kx0,0,0,-1)
    def shed_y(z):
        return 3.055+(z-2.00)*.239

    kw = [(-1.37,.88,1.13,2.22),(4.63,1.23,1.05,2.31)]
    kd = (1.37,1.25,.182,2.49)
    kb = [(-5.71,1.10,1.13,2.39),(-.06,.96,1.17,2.32)]
    kl = (-4.23,1.02,1.10,2.31)
    wall(south,kx0,kx1,3.075,kw+[kd],cocina,.48)
    wall(north,-kx1,-kx0,3.075,kb,cocina,.48)
    for f, lo, hi, gaps in ((right,kz0+.48,kz1-.48,[]),(left,-kz1+.48,-kz0-.48,[kl])):
        wall(f,lo,hi,3.075,gaps,cocina,.48)
    corners = [(kx0,kz0),(kx0,kz1),(kx1,kz1),(kx1,kz0)]
    for (x,z),(xx,zz) in zip(corners,corners[1:]+corners[:1]):
        m.quad(cocina,(x,3.075,z),(xx,3.075,zz),
               (xx,shed_y(zz)-.076,zz),(x,shed_y(z)-.076,z))
    m.quad(cocina,*[(x,shed_y(z)-.076,z) for x,z in corners])
    m.box(base,((kx0+kx1)/2,.091,(kz0+kz1)/2),(kx1-kx0,.182,kz1-kz0))
    for f, spec, swings in ((south,kw[0],(20,12)),(south,kw[1],(35,51)),
                            (north,kb[0],(22,16)),(north,kb[1],None),(left,kl,(10,27))):
        window(f,spec,swings)
    door(south,kd)
    battered(right,5.42,[(.005,.29,.58),(.35,.27,.54),(1.55,.22,.31),
                         (2.37,.18,.083)],cocina)
    battered(left,-2.82,[(.006,.25,.46),(.34,.24,.41),(1.64,.15,.13),
                         (1.89,.13,.062)],cocina)

    def slab(points):
        area = sum(a[2]*b[0]-a[0]*b[2] for a,b in zip(points,points[1:]+points[:1]))
        if area < 0:
            points.reverse()
        below = [(x,y-.134,z) for x,y,z in points]
        for i in range(1,len(points)-1):
            m.tri(tile_bed,points[0],points[i],points[i+1])
            m.tri(wood,below[0],below[i+1],below[i])
        for i in range(len(points)):
            j = (i+1) % len(points)
            m.quad(wood,below[i],below[j],points[j],points[i])

    def cover(a, b, rad, crown, mat, open_end=False):
        length = hypot(b[0]-a[0],b[2]-a[2])
        nx, nz = (b[2]-a[2])/length,(a[0]-b[0])/length

        def arc(p, r, h):
            return [(p[0]+nx*r*cos(i*pi/4),p[1]+h*sin(i*pi/4),
                     p[2]+nz*r*cos(i*pi/4)) for i in range(5)]
        low, high = arc(a,rad,crown),arc(b,rad*.86,crown*.77)
        for i in range(4):
            m.quad(mat,low[i],low[i+1],high[i+1],high[i])
        if open_end:
            lip = arc((a[0],a[1]-.011,a[2]),rad-.018,crown-.016)
            for i in range(4):
                m.quad(mat,low[i],lip[i],lip[i+1],low[i+1])

    def tile_plane(origin, axis, inward, length, run, upper, eave, rise, salt=0):
        def p(t, v, lift=0):
            return (origin[0]+axis[0]*t+inward[0]*v,eave+rise*v/run+lift,
                    origin[1]+axis[1]*t+inward[1]*v)
        points = [p(-length/2,0),p(length/2,0),p(upper/2,run)]
        if upper > 0:
            points.append(p(-upper/2,run))
        slab(points)
        lanes = max(1,round(length/.335))
        trim_rate = (length-upper)/(2*run)
        for i in range(lanes):
            t = ((i+.5)/lanes-.5)*length
            limit = min(run,(length/2-abs(t)-.085)/trim_rate) if trim_rate else run
            for j in range(ceil(limit/.615)):
                a = -.033 if j == 0 else j*.615-.013
                b = min(limit,(j+1)*.615+.017)
                if b <= a+.035:
                    continue
                tone = (i+i//3+j//2+2*(i//9)+salt) % 4
                cover(p(t,a,.014),p(t,b,.012),.117,.106,clays[tone],j == 0)

    def ridge(a, b):
        span = hypot(b[0]-a[0],b[2]-a[2])
        count = max(1,round(span/.52))
        def pos(t):
            return tuple(x+(y-x)*t for x,y in zip(a,b))
        for i in range(count):
            cover(pos(i/count),pos((i+1)/count+.008/span),.186,.151,
                  clays[(i+i//3+1)%4],i == 0)

    x0, x1, z0, z1 = -8.67,4.14,-5.64,-.98
    mx, mz, hip, eave, rise = (x0+x1)/2,(z0+z1)/2,2.08,3.19,.88
    rx0, rx1 = x0+hip,x1-hip
    for z, side in ((z0,1),(z1,-1)):
        tile_plane((mx,z),(1,0),(0,side),x1-x0,(z1-z0)/2,rx1-rx0,eave,rise,2)
        for i in range(20):
            x = x0+.29+i*(x1-x0-.58)/19
            inner = eave+rise*min(.76/((z1-z0)*.5),(x-x0)/hip,(x1-x)/hip)
            m.beam(wood,(x,eave-.165,z-.032*side),(x,inner-.17,z+.76*side),.111,.125)
    for x, side in ((x0,1),(x1,-1)):
        tile_plane((x,mz),(0,1),(side,0),z1-z0,hip,0,eave,rise,1)
        for i in range(6):
            z = z0+.48+i*(z1-z0-.96)/5
            m.beam(wood,(x-.026*side,eave-.161,z),(x+.65*side,eave+.08,z),.11,.12)
        for z in (z0,z1):
            ridge((x,eave+.021,z),(x+side*hip,eave+rise+.034,mz))
    ridge((rx0-.10,eave+rise+.077,mz),(rx1+.10,eave+rise+.077,mz))

    # A continuous shed drains over the summer porch. Its east verge is cut around the flue.
    notch, rf, rb = 7.47, 2.00, 6.10
    for a,b,c,d in ((-2.70,notch,rf,rb),(notch,8.05,rf,3.71),(notch,8.05,4.41,rb)):
        tile_plane(((a+b)/2,c),(1,0),(0,1),b-a,d-c,b-a,shed_y(c),shed_y(d)-shed_y(c))
    ridge((-2.70,shed_y(rb)+.031,rb),(8.05,shed_y(rb)+.031,rb))
    for i in range(16):
        x = -2.50+i*.68
        m.beam(wood,(x,shed_y(rf)-.15,rf-.05),(x,shed_y(rf+.69)-.13,rf+.69),.109,.12)

    # The kitchen firebox narrows twice before the continuous fired-clay lining appears.
    flue_z = 4.06
    battered(right,flue_z,[(.007,1.00,1.01),(.35,.99,.97),(1.35,.93,.91),
                           (1.65,.84,.85),(2.28,.53,.70),(2.62,.415,.64),
                           (4.11,.415,.64)],cocina,buried=.205)
    cx = kx1+.216
    def flue_course(mat, y, h, w, d, rim):
        for side in (-1,1):
            m.box(mat,(cx,y,flue_z+side*(d-rim)/2),(w,h,rim))
            m.box(mat,(cx+side*(w-rim)/2,y,flue_z),(rim,h,d-2*rim))
    flue_course(stone,4.125,.109,1.01,1.005,.177)
    flue_course(clays[2],4.231,.12,.84,.835,.125)
    flue_course(clays[0],4.327,.074,.87,.86,.132)
    m.box(dark,(cx,4.124,flue_z),(.62,.013,.62))
    for z in (3.703,4.419):
        m.beam(tile_bed,(7.47,shed_y(z)+.055,z),(8.07,shed_y(z)+.055,z),.087,.089)

    def pole(mat, a, b, r0, r1, sides=7, ends=(True,True)):
        x,y,z = (bb-aa for aa,bb in zip(a,b))
        flat = hypot(x,z)
        length = hypot(flat,y)
        nx,nz = (z/flat,-x/flat) if flat > .0001 else (1,0)
        other = (y*nz/length,(z*nx-x*nz)/length,-y*nx/length)
        def ring(o, r):
            return [(o[0]+r*(nx*cos(t)+other[0]*sin(t)),o[1]+r*other[1]*sin(t),
                     o[2]+r*(nz*cos(t)+other[2]*sin(t))) for t in (tau*j/sides for j in range(sides))]
        one,two = ring(a,r0),ring(b,r1)
        for i in range(sides):
            j = (i+1) % sides
            m.quad(mat,one[i],one[j],two[j],two[i])
        for i in range(1,sides-1):
            if ends[0]:
                m.tri(mat,one[0],one[i+1],one[i])
            if ends[1]:
                m.tri(mat,two[0],two[i],two[i+1])

    court = [(west,inside),(east,inside),(east,front),(kx1,front),
             (kx1,kz0),(kx0,kz0),(kx0,kz1),(west,kz1)]
    m.prism(gravel,court,0,.084)
    m.prism(stone,[(-.54,front),(3.10,front),(3.10,inside),(-.54,inside)],0,.105)

    def flags(x0,x1,z0,z1,cols,rows,y):
        for j in range(rows):
            z = z0+(z1-z0)*j/rows+.009
            zz = z0+(z1-z0)*(j+1)/rows-.009
            for i in range(-1 if j % 2 else 0,cols):
                offset = (j%2)*.49
                x = max(x0,x0+(x1-x0)*(i+offset)/cols)+.01
                xx = min(x1,x0+(x1-x0)*(i+1+offset)/cols)-.01
                cut = .024+.017*((i+j)%3)
                ring = [(x,y,z+cut),(x,y,zz),(xx-cut,y,zz),(xx,y,zz-cut),(xx,y,z),(x+cut,y,z)]
                for k in range(1,len(ring)-1):
                    m.tri(paving[(i+2*j+j//2)%3],ring[0],ring[k],ring[k+1])
    flags(-.48,3.05,front,inside,4,5,.127)
    flags(.32,2.22,inside,-.19,2,2,.106)
    for i in range(3):
        x, xx = -.39+i*1.107,-.39+(i+1)*1.107-.011
        z, zz = front-.52,front+.011
        m.quad(stone,(x,.014,z),(x,.128,zz),(xx,.128,zz),(xx,.014,z))
        for q, rev in ((x,False),(xx,True)):
            ring = [(q,0,z),(q,0,zz),(q,.128,zz),(q,.014,z)]
            m.quad(stone,*(reversed(ring) if rev else ring))

    def garden_wall(f, start, end, h):
        wall(f,start,end,h,[],adobe,.38)
        section = [(.052,h-.025),(.052,h+.028),(-.017,h+.069),(-.19,h+.095),
                   (-.358,h+.066),(-.428,h+.026),(-.428,h-.025)]
        n = max(1,round((end-start)/.58))
        for i in range(n):
            a,b = start+i*(end-start)/n+.006,start+(i+1)*(end-start)/n-.006
            l = [at(f,a,y,d) for d,y in section]
            r = [at(f,b,y,d) for d,y in section]
            mat = clays[(i//2+i)%4]
            for j in range(len(l)-1):
                m.quad(mat,l[j],l[j+1],r[j+1],r[j])
            for j in range(1,len(l)-1):
                if i == 0:
                    m.tri(mat,l[0],l[j+1],l[j])
                if i == n-1:
                    m.tri(mat,r[0],r[j],r[j+1])

    garden_wall(frontwall,east,kx1,.82)
    garden_wall(face(kx1,0,0,1),front+.38,kz0,.90)
    garden_wall(westwall,-kz1+.38,-inside,1.23)
    yard_back = face(0,kz1,-1,0)
    garden_wall(yard_back,-kx0,4.61,1.29)
    garden_wall(yard_back,5.91,-west,1.29)
    leaf(yard_back,4.66,.102,1.20,1.14,1,0,-.17)
    for f,u,h in ((frontwall,7.32,1.16),(westwall,-4.18,1.43),(yard_back,4.46,1.47)):
        battered(f,u,[(.003,.25,.34),(.34,.24,.31),(h-.12,.17,.13),(h,.16,.070)],adobe)

    garden_beds = [
        [(4.07,-4.49),(7.17,-4.49),(7.17,-.66),(6.34,-.75),(5.58,-1.32),(4.51,-2.70)],
        [(-7.60,.73),(-5.40,.33),(-2.00,-.23),(-1.31,.10),(-1.50,.90),
         (-2.60,1.38),(-4.87,1.63),(-6.42,2.79),(-7.60,3.08)]]
    for outline in garden_beds:
        m.prism(soil,outline,.080,.131)
        for (x,z),(xx,zz) in zip(outline,outline[1:]+outline[:1]):
            m.beam(stone,(x,.142,z),(xx,.142,zz),.083,.073)
    for i in range(7):
        x, z = -4.92+i*.63,4.74-i*.36+.19*sin(i)
        m.prism(paving[(i+1)%3],[(x-.31,z-.11),(x-.19,z-.27),(x+.23,z-.23),
                (x+.36,z+.02),(x+.16,z+.22),(x-.24,z+.21)],.082,.110)

    # Split willow latillas span between peeled rafters. The finger-width gaps cast real stripes.
    deck = [(-.41,-.19),(7.49,-.19),(7.61,-.02),(7.61,kz0),(-.41,kz0)]
    m.prism(stone,deck,.082,.140)
    flags(-.36,7.46,-.14,kz0,8,3,.156)
    for i,x in enumerate((-.06,3.49,7.34)):
        z = .17+.029*(i%2)
        m.cyl(stone,(x,.222,z),.194,.14,8,.175)
        pole(wood,(x,.26,z),(x+.032*(1-i),2.48,z+.025),.127,.106,9)
        for side in (-1,1):
            if (i,side) in ((0,-1),(2,1)):
                continue
            m.beam(gate,(x,2.035,z),(x+side*.54,2.45,z+.015),.095,.108)
        trim(iron,face(x,z,1,0),0,2.39,.113,.067,.067,.039)
    for a,b in ((-.37,3.515),(3.522,7.78)):
        m.box(wood,((a+b)/2,2.485,.19),(b-a,.211,.207))
    m.box(wood,(3.67,2.705,2.46),(8.10,.195,.221))
    for i in range(11):
        x = -.29+i*.789
        pole(gate,(x,2.565,-.198),(x+.019*sin(i),2.785,2.59),.075,.094)
    for i in range(16):
        z = -.127+i*.169
        y = 2.682+(z+.12)*.077
        seams = [-.455,2.07,4.43,7.81] if i % 2 else [-.455,2.88,5.24,7.81]
        for j,(a,b) in enumerate(zip(seams,seams[1:])):
            tag = (i+2*j) % 4
            pole(cane if tag else cane_dark,(a+.008,y+.008*sin(i+j),z),
                 (b-.008,y+.011*sin(2*i+j),z+.019*sin(i+j)),.046+.004*tag,.043,6,(j==0,j==2))

    # A banco and a pair of water jars furnish the cool end of the kitchen porch.
    m.box(cocina,(4.71,.332,2.112),(2.24,.354,.52))
    m.box(stone,(4.71,.523,2.078),(2.36,.096,.61))
    m.box(cocina,(6.66,.457,2.076),(1.24,.601,.59))
    m.box(wood,(6.66,.788,2.044),(1.34,.097,.67))
    def olla(x,y,z,scale,mat):
        profile = [(0,.143),(.07,.207),(.24,.283),(.43,.285),(.55,.21),
                   (.60,.13),(.67,.10),(.69,.139),(.73,.137),(.735,.092),(.65,.077)]
        sides = 10 if scale >= 1 else 8
        rings = [[(x+r*scale*cos(tau*i/sides),y+h*scale,z+r*scale*sin(tau*i/sides))
                  for i in range(sides)] for h,r in profile]
        for j,(a,b) in enumerate(zip(rings,rings[1:])):
            for i in range(sides):
                k = (i+1)%sides
                m.quad(mat if j < 8 else terra,a[i],b[i],b[k],a[k])
        m.cyl(dark,(x,y+.649*scale,z),.077*scale,.014*scale,sides)
    olla(6.39,.835,2.036,1.11,terra)
    olla(6.94,.835,2.035,.69,gold)

    def agave(x,z,scale,angle):
        y = .133
        for whorl,count,length,height,width in ((0,11,.83,.57,.125),(1,8,.50,.82,.096),(2,5,.24,1.02,.068)):
            for i in range(count):
                theta = angle+tau*i/count+whorl*.65
                dx,dz = cos(theta),sin(theta)
                reach = scale*length*(1+.11*sin(i*2.7+angle))
                h = scale*height*(1+.16*cos(i*1.9+whorl))
                root = (x+.034*dx,y,z+.034*dz)
                tip = (x+dx*reach,y+h*(.76 if whorl==0 else 1),z+dz*reach)
                rib = (x+dx*reach*.49,y+h*.71,z+dz*reach*.49)
                w = width*scale
                a = (rib[0]-dz*w,rib[1]-.073*scale,rib[2]+dx*w)
                b = (rib[0]+dz*w,rib[1]-.073*scale,rib[2]-dx*w)
                underside = (rib[0],rib[1]-.116*scale,rib[2])
                for mat,side,other in ((sage_light,a,False),(sage,b,True)):
                    for p,q,r in ((root,side,rib),(side,tip,rib)):
                        if other:
                            q,r = r,q
                        m.tri(mat,p,q,r)
                        m.tri(sage,*(underside if v == rib else v for v in (r,q,p)))

    agave(4.96,-3.63,.93,.6)
    agave(6.59,-1.47,.66,2.2)
    agave(-2.01,.55,1.20,.31)
    agave(-3.33,.95,.58,1.62)
    agave(-5.96,1.47,1.00,2.04)

    # Flattened nopal pads grow from the shoulders of older pads, leaving spaces in the crown.
    def pad(start, shift, w, angle):
        tx,tz = cos(angle),sin(angle)
        stages = [(0,.18),(.17,.65),(.44,.97),(.68,.97),(.88,.70),(1,.16)]
        circles = []
        for h,rad in stages:
            cx,cy,cz = (a+h*d for a,d in zip(start,shift))
            circles.append([(cx+w*rad*(tx*cos(t)+tz*.27*sin(t)),cy,
                             cz+w*rad*(tz*cos(t)-tx*.27*sin(t)))
                            for t in (tau*i/8 for i in range(8))])
        for low, high in zip(circles,circles[1:]):
            for i in range(8):
                j = (i+1)%8
                m.quad(olive_edge if i%4 in (0,3) else olive,low[i],low[j],high[j],high[i])
        for j in range(1,7):
            m.tri(olive,circles[-1][0],circles[-1][j],circles[-1][j+1])
        return tuple(a+d*.90 for a,d in zip(start,shift))

    root = (6.14,.135,-3.11)
    trunk = pad(root,(.042,.53,.06),.182,-.46)
    lobe = pad(trunk,(-.27,.50,.064),.205,-.31)
    high = pad(trunk,(.20,.60,-.04),.231,.35)
    back = pad(root,(.34,.40,.19),.17,.81)
    pad(lobe,(-.28,.39,-.07),.16,-.19)
    pad(lobe,(.015,.54,.12),.20,.96)
    crown = pad(high,(.19,.53,.04),.201,-.49)
    pad(high,(-.15,.45,-.053),.152,.22)
    pad(crown,(.094,.33,-.011),.119,1.03)
    pad(back,(.32,.48,.082),.183,.97)
    pad(back,(.029,.48,.22),.169,1.67)

    def lantern(f,u,y):
        m.beam(iron,at(f,u,y+.21,-.007),at(f,u,y+.21,.345),.047)
        m.beam(iron,at(f,u,y+.18,.327),at(f,u,y+.025,.327),.031)
        m.cyl(iron,at(f,u,y,.327),.142,.110,6,.053)
        m.cyl(lamp,at(f,u,y-.172,.327),.084,.238,6,.113)
        m.cyl(iron,at(f,u,y-.318,.327),.063,.070,6,.102)
        for side in (-1,1):
            m.beam(iron,at(f,u+side*.065,y-.286,.374),at(f,u+side*.099,y-.059,.389),.018)
    lantern(frontwall,-.86,2.43)
    lantern(south,.38,2.30)
    glaze = m.mat("Sea green number tile", "#447676", .37)
    trim(wood,frontwall,-.70,1.68,.016,.305,.237,.048)
    trim(glaze,frontwall,-.70,1.68,.047,.269,.197,.028)
    m.sign("41",at(frontwall,-.70,1.68,.064),.201,.136,color="#ffedc8")
