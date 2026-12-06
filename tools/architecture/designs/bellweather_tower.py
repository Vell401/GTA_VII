"""A split Sierra-granite office tower carrying a faceted weather lantern."""

from functools import lru_cache
from math import atan2, cos, degrees, hypot, pi, sin, tau


TITLE = "Башня Bellweather"
CATEGORY = "Высотка"


def build(m):
    granite = m.mat("Sierra silver granite", "#d4d0c6", .58, finish="concrete")
    pearl = m.mat("Honed pearl granite arrises", "#e7dfd1", .48, finish="concrete")
    ash = m.mat("Silver-gray granite reveals", "#a9a7a5", .61, finish="concrete")
    basalt = m.mat("Charcoal salt-and-pepper plinth", "#69676b", .58, finish="concrete")
    floor = m.mat("Warm terrazzo", "#c5b8a6", .55, finish="concrete")
    frame = m.mat("Midnight anodized aluminum", "#263642", .38, .44)
    blue = (m.mat("Pacific cobalt vision glass", "#31587d", .22, .39),
            m.mat("Sky-blue vision glass", "#527f9d", .23, .36),
            m.mat("Marine vision glass", "#3b6a90", .21, .40))
    enamel = m.mat("Ink blue spandrel enamel", "#344d66", .37, .27)
    nickel = m.mat("Warm brushed nickel", "#b3a995", .33, .61)
    brass = m.mat("Champagne door bronze", "#c6a57b", .32, .55)
    roof = m.mat("Folded blue-gray roofing", "#647785", .43, .47)
    oak = m.mat("Quarter-sawn walnut", "#906850", .54, finish="wood")
    green = m.mat("Polished green marble", "#456460", .32, .15)
    foliage = m.mat("Blue-green lobby foliage", "#638875", .73)
    plaster = m.mat("Pearl lobby plaster", "#e5d8c6", .78, finish="plaster")
    clay = m.mat("Terra-cotta compass inlay", "#be7559", .55)
    clear = m.mat("Clear vestibule glass", "#a9c5cb", .16, .08, alpha=.19)
    light = m.mat("Ivory opal lighting", "#ffe4b9", .30, emission=.71)
    jewel = (m.mat("Sea-ice lantern glass", "#acdcd3", .26, .21, emission=.56),
             m.mat("Opaline lantern glass", "#deebca", .29, .16, emission=.62),
             m.mat("Blue weather glass", "#78afbc", .27, .23, emission=.48))

    def edges(ring):
        return zip(ring, ring[1:] + ring[:1])

    def point(p, y):
        return (p[0], y, p[1])

    def lerp(a, b, t):
        return (a[0] + (b[0]-a[0])*t, a[1] + (b[1]-a[1])*t)

    def scaled(ring, factor):
        return [(x*factor, z*factor) for x, z in ring]

    def wall(mat, a, b, lo, hi):
        m.quad(mat, point(a, lo), point(a, hi), point(b, hi), point(b, lo))

    def bar(mat, a, b, lo, hi, depth, out=0.0):
        dx, dz = b[0]-a[0], b[1]-a[1]
        length = hypot(dx, dz)
        m.box(mat, ((a[0]+b[0])/2 + dz*out/length, (lo+hi)/2,
                    (a[1]+b[1])/2 - dx*out/length),
              (length, hi-lo, depth), yaw=degrees(atan2(-dz, dx)))

    def octagon(x, z, w, d, cut):
        return [(x+u, z+v) for u, v in
                [(-w+cut, -d), (w-cut, -d), (w, -d+cut), (w, d-cut),
                 (w-cut, d), (-w+cut, d), (-w, d-cut), (-w, -d+cut)]]

    def sleeve(mat, bottom, lo, top, hi):
        for (a, b), (c, d) in zip(edges(bottom), edges(top)):
            m.quad(mat, point(a, lo), point(c, hi), point(d, hi), point(b, lo))

    # The central notch cuts through the portico roof as well as the tower.
    plinth = [(-14.65,-17.35), (14.65,-17.35), (21.00,-11.00), (21.00,8.35),
              (14.47,14.88), (-14.47,14.88), (-21.00,8.35), (-21.00,-11.00)]
    canopy = [(-14.50,-16.40), (-5.35,-16.40), (-2.80,-9.07), (2.80,-9.07),
              (5.35,-16.40), (14.50,-16.40), (20.18,-10.72), (20.18,8.06),
              (14.30,13.94), (-14.30,13.94), (-20.18,8.06), (-20.18,-10.72)]
    deck = .15
    shaft = 8.66
    m.prism(basalt, plinth, 0, .09)
    m.prism(floor, plinth, .09, deck)
    m.quad(floor, (-3.45,.15,-17.35), (3.45,.15,-17.35),
           (3.45,.012,-19.05), (-3.45,.012,-19.05))
    for hand in (-1, 1):
        x = hand*3.45
        ramp_side = [(x,.012,-19.05), (x,0,-17.35), (x,.15,-17.35)]
        m.tri(basalt, *(ramp_side if hand < 0 else ramp_side[::-1]))
    m.prism(oak, scaled(canopy, .998), 7.12, 7.27)
    m.prism(frame, scaled(canopy, 1.001), 7.27, 7.48)
    m.prism(granite, canopy, 7.48, 8.36)
    m.prism(nickel, scaled(canopy, 1.005), 8.36, 8.47)
    m.prism(ash, scaled(canopy, .997), 8.47, shaft)

    # Each pier opens into a faceted capital that bears on the transfer slab.
    for hand in (-1, 1):
        for xx, z in ((6.72,-14.32), (13.22,-14.32), (18.35,-8.32),
                      (18.35,-.10), (18.35,7.08), (11.32,12.12), (4.25,12.12)):
            x = hand*xx
            foot = octagon(x, z, .81, .89, .22)
            neck = octagon(x, z, .61, .65, .18)
            m.prism(basalt, foot, deck, .45)
            m.prism(ash, octagon(x, z, .74, .82, .22), .45, .73)
            m.prism(pearl, neck, .73, 5.96)
            m.prism(nickel, octagon(x,z,.63,.67,.19), 5.96, 6.05)
            sleeve(granite, neck, 6.05, octagon(x,z,.96,1.03,.30), 7.13)
            if z < -13:
                m.box(nickel, (x,3.37,z-.661), (.29,5.12,.035))
                m.box(light, (x,5.28,z-.686), (.18,.44,.038))
    m.sign("BELLWEATHER", (-9.80,7.93,-16.42), 6.79,.51, color="#3b4e58")
    m.sign("240", (13.22,2.50,-15.005), .76,.38, color="#604b3d")

    lobby = [(-10.93,-10.76), (-3.98,-10.76), (-2.25,-8.24), (2.25,-8.24),
             (3.98,-10.76), (10.93,-10.76), (15.57,-6.12), (15.57,6.35),
             (10.96,10.96), (-10.96,10.96), (-15.57,6.35), (-15.57,-6.12)]
    for i, (a, b) in enumerate(edges(lobby)):
        if i == 2:
            wall(clear, a, b, 2.85, 7.11)
            bar(brass, a, b, 2.64, 2.85, .55)
            for x in (-2.18,-1.47,1.47,2.18):
                m.box(brass, (x,1.40,-8.24), (.105,2.50,.22))
            for x in (-1.83,1.83):
                wall(clear, (x-.31,-8.24), (x+.31,-8.24), .21, 2.63)
            for x in (-.715,.715):
                wall(clear, (x-.68,-8.04), (x+.68,-8.04), .19,2.60)
                m.box(nickel, (x,.245,-8.07), (1.38,.13,.09))
                m.box(brass, (x,2.56,-8.07), (1.38,.08,.09))
                handle = .14 if x > 0 else -.14
                m.box(brass, (handle,1.30,-8.15), (.035,.59,.045))
                for y in (1.02,1.58):
                    m.box(brass, (handle,y,-8.10), (.045,.05,.11))
            m.box(frame, (0,deck+.022,-8.65), (3.06,.044,.76))
            for j in range(10):
                m.box(nickel, (0,deck+.051,-8.98+j*.073), (2.90,.012,.017))
            continue
        if i == 8:
            bar(ash, a, b, deck, 7.12,.30)
            m.box(frame, (0,1.57,11.14), (3.23,2.84,.12))
            for x in (-.76,.76):
                m.box(nickel, (x,1.57,11.225), (1.46,2.65,.08))
                m.box(frame, (x,1.22,11.282), (1.04,.07,.07))
            for x in (-7.05,7.05):
                m.box(frame, (x,3.34,11.145), (3.19,1.60,.14))
                for j in range(7):
                    m.box(nickel, (x,2.70+j*.215,11.23), (2.91,.068,.095))
            continue
        count = max(1, round(hypot(b[0]-a[0], b[1]-a[1])/2.65))
        bar(green, a, b, deck, .50, .26)
        bar(brass, a, b, .50, .59, .31)
        for j in range(count):
            p, q = lerp(a,b,(j+.013)/count), lerp(a,b,(j+.987)/count)
            wall(clear,p,q,.59,7.11)
            u = j/count
            bar(frame, lerp(a,b,u-.008/count), lerp(a,b,u+.008/count), .52,7.12,.18)
        bar(nickel,a,b,2.78,2.87,.17)
        bar(frame,a,b,5.60,5.68,.15)

    # A shallow V in the folded nickel canopy is centred on the recessed doors.
    near = [(-4.75,4.27,-15.50), (0,3.92,-17.04), (4.75,4.27,-15.50)]
    far = [(-3.67,5.22,-10.06), (0,4.83,-8.78), (3.67,5.22,-10.06)]
    def underside(p):
        return (p[0],p[1]-.17,p[2])
    for j in range(2):
        a,b,c,d = near[j],far[j],far[j+1],near[j+1]
        m.tri(roof,a,b,c)
        m.tri(roof,a,c,d)
        m.tri(oak,underside(d),underside(c),underside(a))
        m.tri(oak,underside(c),underside(b),underside(a))
        m.quad(nickel,underside(a),a,d,underside(d))
        m.quad(nickel,underside(c),c,b,underside(b))
    for j in (0,2):
        a,b = (far[j],near[j]) if j == 0 else (near[j],far[j])
        m.quad(nickel,underside(a),a,b,underside(b))
        m.beam(brass, (near[j][0]*.90,4.27,-15.29), (far[j][0]*1.30,7.13,-13.80), .083)
    for x in (-10.8,-7.4,7.4,10.8):
        m.box(light, (x,7.091,-12.63), (.85,.058,.17))
    for x in (-17.36,17.36):
        for z in (-4.2,2.8,8.3):
            m.box(light,(x,7.093,z),(.16,.055,.82))

    m.box(plaster, (0,3.64,5.95), (23.0,6.98,3.46))
    for x in (-8.75,-5.61):
        m.box(frame, (x,1.64,4.17), (2.61,2.98,.16))
        for dx in (-.59,.59):
            m.box(nickel, (x+dx,1.61,4.068), (1.14,2.76,.10))
        m.box(green, (x,3.40,4.13), (.59,.25,.19))
        m.box(light, (x,3.40,4.02), (.18,.075,.05))
    # Compass rose in the far lobby wall, behind the staffed side of the counter.
    m.box(green, (3.58,3.63,4.17), (9.94,6.96,.21))
    hub = (3.58,4.31,4.01)
    for i in range(8):
        angle = tau*i/8
        x, y, z = hub
        dx, dy = sin(angle),cos(angle)
        radius = 2.04 if i%2 == 0 else 1.13
        l = (x-.36*dy+.44*dx,y+.36*dx+.44*dy,z-.04)
        r = (x+.36*dy+.44*dx,y-.36*dx+.44*dy,z-.04)
        tip = (x+radius*dx,y+radius*dy,z-.055)
        nose = (x+.52*dx,y+.52*dy,z-.20)
        for mat, a,b in ((brass,hub,l),(pearl,l,tip),(clay,tip,r),(brass,r,hub)):
            m.tri(mat, a,b,nose)
    desk = octagon(3.50,-.50,3.69,.84,.39)
    m.prism(green, octagon(3.50,-.50,3.52,.72,.34),deck,.33)
    m.prism(oak, desk,.33,1.20)
    for j in range(22):
        m.box(brass, (.43+j*.29,.76,-1.354), (.026,.78,.035))
    m.prism(pearl,octagon(3.50,-.50,3.78,.91,.40),1.20,1.32)
    for x in (2.25,5.11):
        m.box(nickel,(x,1.415,-.42),(.18,.19,.15))
        m.box(frame,(x,1.62,-.42),(.61,.39,.09))
    for x in (-10.72,10.72):
        for z in (-3.22,-.13):
            for dz in (-.67,.67):
                m.box(nickel,(x,.39,z+dz),(.65,.48,.12))
            m.box(oak,(x,.66,z),(.85,.18,1.94))
    for x in (-11.89,11.89):
        m.cyl(green,(x,.56,-6.22),.48,.82,12,.64)
        m.cyl(basalt,(x,.977,-6.22),.55,.02,12)
        for j in range(9):
            a = tau*j/9
            dx,dz = cos(a),sin(a)
            base = (x,.98,-6.22)
            rib = (x+.45*dx,1.75,-6.22+.45*dz)
            tip = (x+.87*dx,1.95+(j%3)*.14,-6.22+.87*dz)
            wing = (rib[0]-.20*dz,rib[1]-.08,rib[2]+.20*dx)
            other = (rib[0]+.20*dz,rib[1]-.08,rib[2]-.20*dx)
            lower_rib = (rib[0],rib[1]-.035,rib[2])
            rim = [base,wing,tip,other]
            for a,b in edges(rim):
                m.tri(foliage,a,b,rib)
                m.tri(foliage,b,a,lower_rib)

    # The body has four broad glazed cut corners. The front fissure is 5.75 m deep.
    body = [(-13.0,-14.30), (-5.30,-14.30), (-3.02,-8.55), (3.02,-8.55),
            (5.30,-14.30), (13.0,-14.30), (18.70,-8.60), (18.70,7.25),
            (13.10,12.85), (5.15,12.85), (3.10,9.12), (-3.10,9.12),
            (-5.15,12.85), (-13.10,12.85), (-18.70,7.25), (-18.70,-8.60)]
    height = (131.4,147.2,141.2,141.2,147.2,131.4,123.0,123.0,
              130.3,145.5,141.8,141.8,145.5,130.3,123.0,123.0)
    count = len(body)
    length = [hypot(b[0]-a[0],b[1]-a[1]) for a,b in edges(body)]
    normals = [((b[1]-a[1])/length[i],(a[0]-b[0])/length[i])
               for i,(a,b) in enumerate(edges(body))]

    @lru_cache(None)
    def outline(distance):
        ring = []
        for i,(x,z) in enumerate(body):
            (a,b),(c,d) = normals[i-1],normals[i]
            reach = distance/(1+a*c+b*d)
            ring.append((x+(a+c)*reach,z+(b+d)*reach))
        return ring

    def xy(i,u,out):
        ring = outline(out)
        return lerp(ring[i],ring[(i+1)%count],u)

    def ridge(i,u):
        return height[i]+(height[(i+1)%count]-height[i])*u

    def clipped(mat,a,b,ya,yb,lo,hi):
        # Clip a rectangular course against the individual pitch of its roof edge.
        if lo >= max(ya,yb) or hi <= lo:
            return
        if hi <= min(ya,yb):
            wall(mat,a,b,lo,hi)
            return
        source = [(0.,lo),(0.,hi),(1.,hi),(1.,lo)]
        polygon = []
        for (u,y),(v,h) in edges(source):
            gap, end = ya+(yb-ya)*u-y, ya+(yb-ya)*v-h
            if gap >= 0:
                polygon.append(point(lerp(a,b,u),y))
            if (gap > 0 and end < 0) or (gap < 0 and end > 0):
                f = gap/(gap-end)
                polygon.append(point(lerp(a,b,u+(v-u)*f),y+(h-y)*f))
        for j in range(1,len(polygon)-1):
            m.tri(mat,polygon[0],polygon[j],polygon[j+1])

    def skin(mat,i,u,v,lo,hi,out):
        clipped(mat,xy(i,u,out),xy(i,v,out),ridge(i,u)-1.06,ridge(i,v)-1.06,lo,hi)

    recess_sides = (1,3,9,11)
    slot = (2,10)
    corners = (5,7,13,15)
    long_sides = (6,14)
    storey = 3.74
    for i,(a,b) in enumerate(edges(body)):
        end = (i+1)%count
        m.quad(frame,point(a,shaft),point(a,height[i]),point(b,height[end]),point(b,shaft))
        bays = 6 if i in long_sides else 2 if i in corners else 3
        for level in range(38):
            y = shaft+level*storey
            if y >= max(height[i],height[end])-1.06:
                break
            if i in recess_sides:
                skin(ash,i,.012,.979,y+.046,y+storey-.045,.105)
                continue
            trim = .56 if i in corners+slot else 1.04 if level%3==0 else .79
            skin(enamel if i in corners+slot else granite,i,0,1,y+.04,y+trim,.14)
            skin(nickel if i in corners else ash,i,0,1,y+trim,y+trim+.10,.16)
            if level in (11,24) and i in long_sides+corners:
                for j in range(5):
                    h = y+trim+.30+j*.47
                    skin(roof,i,.035,.965,h,h+.17,.17)
                continue
            for j in range(bays):
                phase = (i+j//2+level//5)%8
                tone = 1 if phase in (2,3) else 0 if phase in (0,6) else 2
                if i in slot:
                    tone = 0 if j != 1 else 2
                skin(blue[tone],i,(j+.018)/bays,(j+.982)/bays,
                     y+trim+.13,y+storey-.085,.062)
        if i in recess_sides:
            skin(frame,i,.54,.69,shaft,150,.127)
            skin(nickel,i,.549,.566,shaft,150,.15)
        if i in long_sides+slot:
            u = .5 if i in long_sides else .33
            stations = (.048,.32,.61) if i in long_sides else (.024,.15,.29)
            du, shoulder, nose = stations
            for left,right,d0,d1,mat in ((u-du,u,shoulder,nose,granite if i in long_sides else nickel),
                                         (u,u+du,nose,shoulder,ash if i in long_sides else frame)):
                clipped(mat,xy(i,left,d0),xy(i,right,d1),ridge(i,left)-.78,
                        ridge(i,right)-.78,shaft,150)

    # Bent corner cladding wraps from one elevation into the next. Narrow dark
    # joints separate the double-storey panels all the way up the sloping shoulders.
    for i in range(count):
        prev = (i-1)%count
        inside = i in (2,3,10,11)
        wide = 1.24 if i in (0,5,8,13) else 1.08
        width, depth = (.25,.16) if inside else (wide,.74)
        path = [(prev,1-width/length[prev],.075),
                (prev,1-width/length[prev],depth*.46),
                (i,0,depth), (i,width/length[i],depth*.46), (i,width/length[i],.075)]
        for k,((sa,ua,da),(sb,ub,db)) in enumerate(zip(path,path[1:])):
            a,b = xy(sa,ua,da),xy(sb,ub,db)
            ya,yb = ridge(sa,ua),ridge(sb,ub)
            surf = frame if inside else (ash,pearl,granite,ash)[k]
            for course in range(19):
                lo = shaft+2*course*storey
                if lo >= max(ya,yb):
                    break
                seam = lo+2*storey-.069
                clipped(surf,a,b,ya,yb,lo,seam)
                clipped(frame if inside else ash,a,b,ya,yb,seam,lo+2*storey)

    # Each shoulder drains down a separate folded metal roof pan. The four raised
    # granite lips of the fissures provide actual seats for the lantern's struts.
    inner = scaled(body,.34)
    landing = 143.47
    for i,(a,b) in enumerate(edges(body)):
        k = (i+1)%count
        ya,yb = height[i],height[k]
        for mat,drop0,drop1,d in ((frame,1.19,.88,.25),(granite,.88,.19,.34),
                                  (nickel,.19,0,.38)):
            p,q = xy(i,0,d),xy(i,1,d)
            m.quad(mat,point(p,ya-drop0),point(p,ya-drop1),
                   point(q,yb-drop1),point(q,yb-drop0))
        for drop,outer,back in ((1.19,.25,0),(.88,.34,.25),(.19,.38,.34)):
            m.quad(ash,point(xy(i,0,outer),ya-drop),point(xy(i,1,outer),yb-drop),
                   point(xy(i,1,back),yb-drop),point(xy(i,0,back),ya-drop))
        p,q = point(xy(i,0,.38),ya),point(xy(i,1,.38),yb)
        c,d = point(inner[i],landing),point(inner[k],landing)
        m.tri(roof,p,c,d)
        m.tri(roof,p,d,q)
        m.beam(nickel,p,c,.105,.15)
    m.prism(frame,inner,landing-.08,landing+.14)
    m.cyl(frame,(0,147.04,.03),2.20,6.90,12,1.88)
    for j in range(7):
        m.cyl(roof,(0,144.36+j*.88,.03),2.24-j*.045,.19,12)

    # A cut-glass lantern. The girdle turns by half a facet relative to the heel
    # and table so the daytime planes and the luminous night facets coincide.
    def lantern_ring(w,d,y,angle,cx=0.0):
        return [(cx+w*cos(tau*j/8+angle),y,d*sin(tau*j/8+angle)) for j in range(8)]

    foot = lantern_ring(3.65,3.04,151.0,-pi/2)
    belt = lantern_ring(7.43,5.67,158.70,-pi/2+pi/8)
    tip = lantern_ring(.86,.66,170.03,-pi/2,-.53)
    for x,z in ((-5.30,-14.30),(5.30,-14.30),(-5.15,12.85),(5.15,12.85)):
        low = 147.12 if z<0 else 145.42
        sx,sz = (1 if x>0 else -1),(1 if z>0 else -1)
        seat = (sx*2.58,150.84,sz*2.15)
        for dx in (-.26,.26):
            m.beam(nickel,(x+dx,low,z-sz*.43),(seat[0]+dx,seat[1],seat[2]),.31,.53)
        m.beam(frame,(sx*4.32,landing+.1,sz*2.92),seat,.45,.53)
    m.prism(nickel,[(x,z) for x,y,z in foot],150.46,151.0)
    for i in range(8):
        k = (i+1)%8
        f,g,b,c,t,v = foot[i],foot[k],belt[i],belt[k],tip[i],tip[k]
        m.tri(jewel[(i+1)%3],f,b,g)
        m.tri(jewel[i%3],g,b,c)
        m.tri(jewel[(i+2)%3],b,v,c)
        m.tri(jewel[(i+1)%3],b,t,v)
        for a,p,w in ((f,b,.130),(g,b,.092),(b,t,.129),(b,v,.104),(b,c,.16)):
            m.beam(nickel,a,p,w)
    m.prism(nickel,[(x,z) for x,y,z in tip],170.03,170.34)
    m.cyl(nickel,(-.53,171.68,0),.43,2.68,8,.13)
    m.cyl(light,(-.53,173.20,0),.145,.40,8,.10)
