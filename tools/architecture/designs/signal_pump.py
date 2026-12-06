"""Signal Hill district waterworks, with a riveted elevated reservoir and pump hall."""

from math import ceil, cos, dist, pi, sin, sqrt, tau


TITLE = "Водонапорная станция Signal Hill"
CATEGORY = "Инфраструктура"


def build(m):
    tank = m.mat("Sea-glass reservoir enamel", "#659c96", .48, .24)
    belly = m.mat("Shaded turquoise belly plates", "#507e7b", .55, .28)
    strap = m.mat("Rolled reservoir plate seams", "#527f7d", .54, .35)
    rivet = m.mat("Raised galvanized rivets", "#89a6a0", .48, .42)
    iron = m.mat("Blue-grey structural iron", "#425d63", .54, .36)
    edge = m.mat("Weathered steel flanges", "#667f7f", .51, .42)
    dark = m.mat("Blackened machine iron", "#34454a", .57, .36)
    patina = m.mat("Oxidized folded copper", "#487575", .54, .38)
    brass = m.mat("Aged utility brass", "#bd995d", .47, .44)
    paint = m.mat("District ivory enamel", "#f0deb5", .7, .07)
    valve = m.mat("Vermilion handwheel enamel", "#bb5e42", .54, .23)
    pipe = m.mat("Cast water-main enamel", "#517c73", .51, .31)
    brick = m.mat("Red coastal common brick", "#a96047", .9, finish="brick")
    clinker = m.mat("Dark clinker plinth", "#794b3e", .87, finish="brick")
    arch = m.mat("Fired arch voussoirs", "#bc7758", .83)
    stone = m.mat("Buff precast sills and keystones", "#cdb994", .84, finish="concrete")
    pad = m.mat("Poured concrete foundations", "#a29884", .9, finish="concrete")
    steel = m.mat("Bottle-green metal joinery", "#365655", .55, .27)
    glass = m.mat("Wired blue-green glazing", "#94b5af", .26, .08, alpha=.34)
    amber = m.mat("Amber bulkhead lenses", "#ffd29a", .32, .03, .44)
    tx, tz = -5.55, -.65

    def radial(angle, radius, y):
        return tx + radius*cos(angle), y, tz + radius*sin(angle)

    def spin(mat, profile, segments=48):
        rings = [[radial(tau*j/segments, r, y) for j in range(segments)] for r, y in profile]
        for lower, upper in zip(rings, rings[1:]):
            for j in range(segments):
                m.quad(mat, lower[j-1], upper[j-1], upper[j], lower[j])

    def unit(v):
        length = sqrt(sum(x*x for x in v))
        return tuple(x/length for x in v)

    def cross(a, b):
        return a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]

    def tube(mat, path, radius, sides=14):
        """Transport a round pipe section continuously through its swept elbows."""
        rings = []
        for i, p in enumerate(path):
            before, after = path[max(i-1, 0)], path[min(i+1, len(path)-1)]
            tangent = unit(tuple(b-a for a, b in zip(before, after)))
            if not rings:
                up = (0, 1, 0) if abs(tangent[1]) < .9 else (1, 0, 0)
            projection = sum(a*b for a, b in zip(up, tangent))
            up = unit(tuple(a - projection*b for a, b in zip(up, tangent)))
            across = cross(tangent, up)
            ring = [tuple(p[k] + radius*(up[k]*cos(tau*j/sides) + across[k]*sin(tau*j/sides))
                          for k in range(3)) for j in range(sides)]
            if rings:
                lower = rings[-1]
                for j in range(sides):
                    m.quad(mat, lower[j-1], lower[j], ring[j], ring[j-1])
            rings.append(ring)
        for ring in (rings[0][::-1], rings[-1]):
            for j in range(1, sides-1):
                m.tri(mat, ring[0], ring[j], ring[j+1])

    # Four splayed, flanged posts carry the reservoir through a square ring girder.
    bottom, top = .56, 13.14

    def post(sx, sz, y):
        half = 3.67 - .91*(y-bottom)/(top-bottom)
        return tx+sx*half, y, tz+sz*half

    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for i, (sx, sz) in enumerate(corners):
        x, _, z = post(sx, sz, bottom)
        cut = [(-.60,-.43),(-.43,-.60),(.43,-.60),(.60,-.43),
               (.60,.43),(.43,.60),(-.43,.60),(-.60,.43)]
        m.prism(pad, [(x+a,z+b) for a,b in cut], 0, .48)
        m.box(dark, (x,.53,z), (.91,.10,.91))
        for a in (-.34,.34):
            for b in (-.34,.34):
                m.cyl(brass, (x+a,.615,z+b), .061, .07, 6)
        foot, head = post(sx,sz,bottom), post(sx,sz,top)
        m.beam(iron, foot, head, .19, .40)
        for sign in (-1,1):
            dx, dz = sign*sx*.137, sign*sz*.137
            m.beam(edge, (foot[0]+dx,foot[1],foot[2]+dz),
                   (head[0]+dx,head[1],head[2]+dz), .38,.064)
        nx, nz = corners[(i+1) % 4]
        for level in (.89,6.76,12.86):
            joint = post(sx,sz,level)
            m.box(iron,joint,(.47,.53,.47))
            if level > 1:
                m.beam(iron,joint,post(nx,nz,level),.22,.36)
        for low, high in ((1.02,6.70),(6.83,12.78)):
            m.beam(edge,post(sx,sz,low),post(nx,nz,high),.123,.106)
            m.beam(iron,post(nx,nz,low),post(sx,sz,high),.112,.10)
        m.beam(iron,post(sx,sz,11.67),radial((5+2*i)*pi/4,5.04,13.05),.21,.23)

    # Pressed hemispherical bottom, water shell and rolled inspection gallery.
    spin(belly,[(.45,10.68),(1.38,10.86),(2.62,11.28),(3.50,11.94),
                (4.11,12.88),(4.46,13.88)])
    m.cyl(tank,(tx,16.98,tz),4.46,6.20,64)
    for r, y in ((2.64,11.29),(3.52,11.96),(4.48,13.92),(4.48,15.65),
                 (4.48,18.79),(4.48,19.96)):
        spin(strap,[(r-.07,y-.055),(r+.018,y-.036),(r+.018,y+.045),(r-.055,y+.059)])
    for j in range(12):
        a = tau*j/12
        m.beam(strap,radial(a,4.455,13.95),radial(a,4.455,20.01),.05,.05)

    def rivet_head(a, y):
        c, s = cos(a), sin(a)
        x, _, z = radial(a,4.455,y)
        ring = [(x-.051*s*cos(tau*j/6),y+.051*sin(tau*j/6),z+.051*c*cos(tau*j/6))
                for j in range(6)]
        nose = radial(a,4.509,y)
        for j in range(6):
            m.tri(rivet,ring[j-1],nose,ring[j])

    for row in (14.02,15.74,18.88,19.86):
        for j in range(64):
            rivet_head(tau*(j+.5)/64,row)
    for j in range(12):
        for y in (14.51,15.03,16.18,16.85,17.53,18.20,19.35):
            rivet_head(tau*j/12,y)

    # The district's winged water drop is painted on the curved middle course.
    def insignia(angle):
        def strip(y0, a0, b0, y1, a1, b1, mat, radius):
            parts = max(1,ceil(max(b0-a0,b1-a1)/.32))
            for j in range(parts):
                t, u = j/parts, (j+1)/parts
                p = radial(angle + (a0+(b0-a0)*t)/4.46, radius, y0)
                q = radial(angle + (a1+(b1-a1)*t)/4.46, radius, y1)
                r = radial(angle + (a1+(b1-a1)*u)/4.46, radius, y1)
                s = radial(angle + (a0+(b0-a0)*u)/4.46, radius, y0)
                if b1 == a1:
                    m.tri(mat,p,q,s)
                else:
                    m.quad(mat,p,q,r,s)
        drop = [(16.32,.08),(16.43,.36),(16.68,.56),(16.98,.61),
                (17.30,.53),(17.65,.32),(18.12,0)]
        for (y,r),(yy,rr) in zip(drop,drop[1:]):
            strip(y,-r,r,yy,-rr,rr,paint,4.50)
        for side in (-1,1):
            for i, reach in enumerate((1.45,1.91,2.38)):
                y = 16.53+.35*i
                a,b = sorted((side*.70,side*reach))
                c,d = sorted((side*.74,side*(reach+.24)))
                strip(y,a,b,y+.175,c,d,paint,4.50)
    insignia(-pi/3)
    insignia(2*pi/3)

    gate = 5*pi/4
    spin(edge,[(4.02,13.04),(5.15,13.04),(5.15,13.21),(4.02,13.21),(4.02,13.04)])
    rails = [gate+.105+(tau-.21)*j/46 for j in range(47)]
    for height, mat, radius in ((13.73,edge,.035),(14.26,brass,.05)):
        tube(mat,[radial(a,5.08,height) for a in rails],radius,6)
    for j in range(19):
        a = gate+.105+(tau-.21)*j/18
        m.beam(iron,radial(a,5.08,13.17),radial(a,5.08,14.26),.072)
        if j % 2 == 0:
            m.beam(iron,radial(a,3.98,12.71),radial(a,5.06,13.05),.12,.15)

    def ladder(a, low, high, r0, r1):
        def point(t, across):
            x,y,z = radial(a,r0+(r1-r0)*t,low+(high-low)*t)
            return x-across*sin(a), y, z+across*cos(a)
        for offset in (-.265,.265):
            m.beam(edge,point(0,offset),point(1,offset),.066,.085)
        count = round((high-low)/.33)
        for j in range(1,count+1):
            m.beam(iron,point(j/count,-.27),point(j/count,.27),.052)
    ladder(gate,.45,13.33,5.66,5.17)
    for y in (1.42,4.28,7.15,10.03,12.89):
        r = 5.66-.49*(y-.45)/12.88
        m.beam(iron,post(-1,-1,y),radial(gate,r,y),.13)
    ladder(pi/3,13.22,20.56,4.80,4.80)
    for y in (13.55,16.35,19.57):
        m.beam(iron,radial(pi/3,4.43,y),radial(pi/3,4.80,y),.09)

    # Scalloped eave, radial standing seams and an octagonal ventilating lantern.
    spin(strap,[(4.44,19.99),(4.68,20.035),(4.72,20.18),(4.56,20.24)])
    spin(patina,[(4.71,20.17),(4.37,20.30),(3.34,20.54),(.87,21.56)])
    for j in range(20):
        a = j*tau/20
        for r0,y0,r1,y1 in ((4.66,20.21,3.34,20.57),(3.34,20.57,.82,21.62)):
            m.beam(edge,radial(a,r0,y0),radial(a,r1,y1),.054,.05)
    m.cyl(dark,(tx,21.84,tz),.76,.86,8)
    for j in range(3):
        m.cyl(edge,(tx,21.59+j*.21,tz),.87,.125,8,.77)
    for j in range(8):
        m.beam(brass,radial(tau*j/8,.80,21.48),radial(tau*j/8,.80,22.26),.074)
    m.cyl(patina,(tx,22.53,tz),1.04,.60,8,.13)
    m.cyl(brass,(tx,22.94,tz),.112,.23,12,.045)

    # The inlet rounds the bottom of the tower and rises into the lowest shell nozzle.
    hall_l, hall_r, front, rear = .58, 10.36, -4.85, 4.65
    line_z, level, bend = -3.48,.99,.73
    path = [(hall_l+.20,level,line_z),(tx+bend,level,line_z)]
    for j in range(1,8):
        a = j*pi/14
        path.append((tx+bend-bend*sin(a),level,line_z+bend*(1-cos(a))))
    path.append((tx,level,tz-bend))
    for j in range(1,8):
        a = j*pi/14
        path.append((tx,level+bend*(1-cos(a)),tz-bend+bend*sin(a)))
    path.append((tx,2.02,tz))
    tube(pipe,path,.335,18)
    m.cyl(pipe,(tx,6.41,tz),.335,8.80,24)
    for y in (2.10,5.53,8.89,10.67):
        m.cyl(dark,(tx,y,tz),.426,.095,18)
        m.cyl(edge,(tx,y+.075,tz),.421,.06,18)
    for x in (hall_l-.10,-1.03,-1.88,-4.06):
        tube(edge,[(x-.065,level,line_z),(x+.065,level,line_z)],.431,16)
    for x in (-.36,-3.78):
        m.box(pad,(x,.225,line_z),(.68,.45,.95))
        m.box(iron,(x,.545,line_z),(.39,.21,.56))
    vx = -1.45
    tube(pipe,[(vx-.34,level,line_z),(vx+.34,level,line_z)],.435,16)
    m.cyl(pipe,(vx,1.37,line_z),.24,.61,16,.20)
    m.cyl(edge,(vx,1.74,line_z),.27,.13,14)
    m.cyl(brass,(vx,1.90,line_z),.064,.25,12)
    wheel = [(vx+.39*cos(tau*j/18),2.02,line_z+.39*sin(tau*j/18)) for j in range(19)]
    tube(valve,wheel,.051,7)
    for j in range(3):
        a = j*tau/3
        m.beam(valve,(vx,1.99,line_z),(vx+.37*cos(a),2.02,line_z+.37*sin(a)),.067)

    # The walls have open, arched reveals; the first plane of glass lies within the brick.
    width, length = hall_r-hall_l, rear-front
    hx = (hall_l+hall_r)/2
    m.box(pad,(hx,.105,(front+rear)/2),(width+.13,.21,length+.13))
    eaves = 4.56

    def elevation(x,z,dx,dz,yaw,span,holes):
        def position(s,y,d):
            return x+dx*s+dz*d, y, z+dz*s-dx*d

        def block(mat,s0,s1,y0,y1,d0,d1):
            m.box(mat,position((s0+s1)/2,(y0+y1)/2,(d0+d1)/2),
                  (s1-s0,y1-y0,d1-d0),yaw)

        def relief(mat,points,d0,d1):
            area = sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(points,points[1:]+points[:1]))
            if area > 0:
                points = points[::-1]
            outer,inner = ([position(s,y,d) for s,y in points] for d in (d1,d0))
            for j in range(1,len(points)-1):
                m.tri(mat,outer[0],outer[j],outer[j+1])
                m.tri(mat,inner[0],inner[j+1],inner[j])
            for j in range(len(points)):
                m.quad(mat,outer[j-1],inner[j-1],inner[j],outer[j])

        def pier(a,b):
            block(brick,a,b,.21,eaves,-.36,0)
            block(clinker,a,b,.21,.63,-.31,.04)
            block(stone,a,b,.63,.72,-.31,.075)

        prev = 0
        for s,w,door in holes:
            radius, border = w/2,.22
            sill,spring,rise = (.21,2.66,.77) if door else (1.05,3.11,.75)
            r = radius+border
            pier(prev,s-r)
            if not door:
                block(brick,s-r,s+r,.21,sill,-.36,0)
                block(clinker,s-r,s+r,.21,.63,-.31,.04)
                block(stone,s-r,s+r,.63,.72,-.31,.075)
            for a,b in ((s-r,s-radius),(s+radius,s+r)):
                block(brick,a,b,sill,spring,-.36,.018)
                block(arch,a-.012,b+.012,spring-.12,spring+.025,-.35,.075)
            def arc_point(t,extra=0):
                return s-(radius+extra)*cos(t),spring+(rise+extra)*sin(t)
            steps = 11
            arc_points = [arc_point(pi*j/steps) for j in range(steps+1)]
            for j in range(steps):
                a,b = j*pi/steps,(j+1)*pi/steps
                left,right = arc_point(a,border),arc_point(b,border)
                relief(brick,[left,right,(right[0],eaves),(left[0],eaves)],-.36,0)
                crown = j == steps//2
                k = border + (.065 if crown else 0)
                relief(stone if crown else arch,[arc_point(a+.005),arc_point(b-.005),
                       arc_point(b-.005,k),arc_point(a+.005,k)],-.36,.106 if crown else .071)
            glazing = arc_points if door else [(s-radius,sill)]+arc_points+[(s+radius,sill)]
            relief(glass,glazing,-.268,-.249)
            for a,b in zip(arc_points,arc_points[1:]):
                m.beam(steel,position(*a,-.188),position(*b,-.188),.068,.084)
            for side in (-1,1):
                c = s+side*(radius-.04)
                block(steel,c-.044,c+.044,sill,spring,-.244,-.137)
            block(steel,s-radius,s+radius,spring-.055,spring+.047,-.237,-.139)
            for t in (pi/4,pi/2,3*pi/4):
                m.beam(steel,position(s,spring,-.19),position(*arc_point(t),-.19),.055,.061)
            if door:
                for side in (-1,1):
                    c = s+side*radius/2
                    block(steel,c-radius*.48,c+radius*.48,sill+.025,spring-.046,-.37,-.246)
                    block(edge,c-radius*.36,c+radius*.36,1.37,2.34,-.25,-.225)
                    block(dark,c-radius*.32,c+radius*.32,1.43,2.28,-.228,-.212)
                    block(edge,c-radius*.39,c+radius*.39,.35,.60,-.25,-.22)
                    block(brass,s+side*.15-.033,s+side*.15+.033,1.04,1.35,-.24,-.125)
                block(stone,s-radius-.13,s+radius+.13,.15,.23,-.30,.37)
                block(pad,s-radius-.29,s+radius+.29,0,.13,.20,.85)
            else:
                for c in (s-radius/3,s+radius/3):
                    block(steel,c-.028,c+.028,sill,spring,-.23,-.155)
                for y in (sill+.06,1.74,2.43):
                    block(steel,s-radius,s+radius,y-.031,y+.031,-.23,-.15)
                block(stone,s-r-.09,s+r+.09,sill-.14,sill+.025,-.32,.18)
            prev = s+r
        pier(prev,span)
        block(clinker,0,span,eaves-.36,eaves-.20,-.34,.044)
        block(arch,-.055,span+.055,eaves-.16,eaves-.065,-.34,.081)

    elevation(hall_l,front,1,0,0,width,[(1.66,1.82,False),(width/2,2.32,True),
                                           (width-1.66,1.82,False)])
    elevation(hall_r,front,0,1,-90,length,[(1.73,1.92,False),(length/2,1.92,False),
                                             (length-1.73,1.92,False)])
    elevation(hall_r,rear,-1,0,180,width,[(2.24,2.12,False),(6.90,1.76,True)])
    elevation(hall_l,rear,0,-1,90,length,[(2.42,2.20,False),(6.75,2.20,False)])
    for z in (front,rear):
        m.profile(brick,[(hall_l,4.55),(hall_r,4.55),(hx,6.08)],z-.14,z+.14)
    roof = [(hall_l-.25,4.54),(hx,6.10),(hall_r+.25,4.54),
            (hall_r+.25,4.71),(hx,6.29),(hall_l-.25,4.71)]
    m.profile(dark,roof,front-.26,rear+.26)
    for j in range(11):
        z = front-.18+(length+.36)*j/10
        for x in (hall_l-.23,hall_r+.23):
            m.beam(edge,(x,4.73,z),(hx,6.31,z),.052,.051)
    m.box(patina,(hx,6.285,(front+rear)/2),(.18,.13,length+.59))
    m.box(stone,(hx,4.99,front-.158),(3.58,.53,.12))
    m.sign("SIGNAL HILL",(hx,4.99,front-.224),3.12,.37,color="#30494a")
    for side in (-1,1):
        x = hx+side*1.63
        m.box(dark,(x,2.47,front-.09),(.22,.40,.17))
        m.box(amber,(x,2.46,front-.191),(.145,.26,.055))
        m.box(edge,(x,2.66,front-.14),(.32,.08,.23))

    # A continuous ridge ventilator and two visible, coupled motor-pump sets.
    m.box(steel,(hx,6.38,1.24),(1.25,1.15,3.16))
    for side in (-1,1):
        x = hx+side*.641
        m.box(dark,(x,6.58,1.24),(.08,.56,2.95))
        for j in range(4):
            m.box(edge,(x+side*.068,6.38+j*.132,1.24),(.145,.052,2.99))
    m.profile(patina,[(hx-.82,6.92),(hx,7.19),(hx+.82,6.92),
                      (hx+.82,7.03),(hx,7.32),(hx-.82,7.03)],-.48,2.96)
    for z in (-1.71,1.74):
        m.box(pad,(hx+.22,.36,z),(3.58,.30,1.23))
        tube(steel,[(hx-.93,1.01,z),(hx+.25,1.01,z)],.42,16)
        for j in range(5):
            x = hx-.82+j*.205
            tube(pipe,[(x-.032,1.01,z),(x+.032,1.01,z)],.466,14)
        tube(brass,[(hx+.22,1.01,z),(hx+.57,1.01,z)],.17,12)
        tube(pipe,[(hx+.53,1.01,z),(hx+1.26,1.01,z)],.50,18)
        m.cyl(pipe,(hx+1.0,1.57,z),.19,.47,14)
        m.cyl(edge,(hx+1.0,1.83,z),.28,.09,14)
