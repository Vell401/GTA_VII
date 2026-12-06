"""A Los Angeles courtyard house with a covered Monterey balcony."""
from math import atan2, cos, degrees, hypot, pi, sin


TITLE = "Каса Patio Aliso"
CATEGORY = "Жильё"


def build(m):
    stucco = m.mat("Aliso limewash", "#f0dcb5", .88, finish="plaster")
    ochre = m.mat("Buff courtyard plaster", "#d4b68f", .88, finish="plaster")
    stone = m.mat("Warm limestone", "#c5ac8b", .88, finish="concrete")
    walnut = m.mat("Oiled balcony timber", "#704839", .70, finish="wood")
    cedar = m.mat("Carved cedar", "#9d6847", .72, finish="wood")
    tile_bed = m.mat("Fired tile channels", "#ad6546", .85)
    clays = [m.mat("Barrel clay " + str(i + 1), color, .78) for i, color in enumerate(
        ("#c9784e", "#c4734b", "#bb6b49", "#d08157"))]
    patio = [m.mat("Patio paver " + str(i + 1), color, .88) for i, color in enumerate(
        ("#bf8968", "#c28d6d", "#b98161"))]
    grout = m.mat("Paving mortar", "#ac9178", .92)
    cobalt = m.mat("Cobalt majolica", "#315e80", .27)
    ivory = m.mat("Ivory majolica", "#ecd7a8", .30)
    amber = m.mat("Ochre majolica", "#d49a49", .30)
    joinery = m.mat("Laurel green joinery", "#405c54", .63, finish="wood")
    glazing = m.mat("Blue green window glass", "#526f73", .22, .21)
    glass_light = m.mat("Reflected sky in fanlights", "#819d99", .22, .16)
    iron = m.mat("Forged iron", "#393b33", .56, .47)
    shadow = m.mat("Deep flue", "#483c34", .95)
    brass = m.mat("Patinated brass", "#ab8850", .44, .54)
    lamplight = m.mat("Amber lantern glass", "#e7bb72", .36, emission=.22)
    agave = m.mat("Agave blue", "#628476", .84)
    agave_light = m.mat("Agave sunlit folds", "#829482", .84)

    # Elevation coordinates measure along the facade and outward from its plaster face.
    def face(x, z, tx, tz):
        return x, z, tx, tz, degrees(atan2(-tz, tx))

    def p(f, u, y, out):
        x, z, tx, tz, _ = f
        return x + u*tx + out*tz, y, z + u*tz - out*tx

    def trim(mat, f, u, y, out, width, height, depth):
        m.box(mat, p(f, u, y, out), (width, height, depth), f[4])

    def block(mat, f, left, right, bottom, top, depth):
        if right > left + .001 and top > bottom + .001:
            trim(mat, f, (left+right)/2, (bottom+top)/2, -depth/2,
                 right-left, top-bottom, depth)

    def arch(f, mat, u, width, spring, rise, top, depth):
        edge = [(u - .5*width*cos(i*pi/14), spring + rise*sin(i*pi/14)) for i in range(15)]
        for (x0, y0), (x1, y1) in zip(edge, edge[1:]):
            m.quad(mat, p(f,x0,y0,0), p(f,x0,top,0), p(f,x1,top,0), p(f,x1,y1,0))
            m.quad(mat, p(f,x1,y1,-depth), p(f,x1,top,-depth),
                   p(f,x0,top,-depth), p(f,x0,y0,-depth))
            m.quad(mat, p(f,x0,y0,0), p(f,x1,y1,0), p(f,x1,y1,-depth), p(f,x0,y0,-depth))
        m.quad(mat, p(f,u-width/2,top,0), p(f,u-width/2,top,-depth),
               p(f,u+width/2,top,-depth), p(f,u+width/2,top,0))

    def window(f, u, w, sill, spring, rise, kind):
        top = spring + rise
        wood_door = kind == "door"
        balcony_door = kind == "french"
        material = walnut if wood_door or balcony_door else joinery
        pane_bottom = sill + (.47 if balcony_door else 0)
        trim(material, f, u, (sill+top)/2, -.225, w+.04, top-sill+.04, .075)
        if wood_door:
            trim(cedar, f, u, (sill+top)/2, -.175, w-.12, top-sill-.045, .04)
            for dx in (-.35, 0, .35):
                trim(walnut, f, u+dx*w, (sill+spring)/2, -.146, .039, spring-sill-.17, .025)
            for y in (sill+.27, spring-.20):
                trim(walnut, f, u, y, -.12, w-.16, .094, .055)
            trim(iron, f, u, spring-.57, -.099, .32, .36, .055)
            for dx in (-.09, .09):
                trim(brass, f, u+dx, spring-.57, -.059, .023, .34, .028)
            trim(brass, f, u+w*.30, sill+1.03, -.09, .075, .15, .12)
        else:
            trim(glazing, f, u, (pane_bottom+top)/2, -.175, w-.10, top-pane_bottom-.09, .04)
            if rise:
                trim(glass_light, f, u, spring+rise/2, -.149, w-.10, rise+.008, .015)
                for angle in (pi/4, pi/2, 3*pi/4):
                    m.beam(material, p(f,u,spring,-.118),
                           p(f,u-.49*w*cos(angle),spring+rise*sin(angle),-.118), .035)
            trim(material, f, u, (sill+spring)/2, -.108, .065, spring-sill, .076)
            rail_y = pane_bottom+(spring-pane_bottom)*.52
            trim(material, f, u, rail_y, -.107, w-.06, .048, .068)
            if balcony_door:
                trim(walnut, f, u, pane_bottom, -.106, w, .074, .070)
        for side in (-1, 1):
            trim(material, f, u+side*(w/2-.032), (sill+spring)/2, -.125,
                 .066, spring-sill, .095)
        trim(material, f, u, spring-.033, -.115, w, .066, .087)
        if kind == "window":
            trim(tile_bed, f, u, sill-.026, -.048, w+.16, .076, .36)

    def wall(f, left, right, bottom, top, openings, mat=stucco, depth=.32):
        end = left
        for u, w, sill, spring, rise, kind in openings:
            a, b = u-w/2, u+w/2
            block(mat, f, end, a, bottom, top, depth)
            block(mat, f, a, b, bottom, sill, depth)
            if rise:
                arch(f, mat, u, w, spring, rise, top, depth)
            else:
                block(mat, f, a, b, spring, top, depth)
            if kind != "passage":
                window(f, u, w, sill, spring, rise, kind)
            end = b
        block(mat, f, end, right, bottom, top, depth)

    def gable(f, left, right, bottom, edge, peak):
        middle = (left+right)/2
        block(stucco, f, left, right, bottom, edge, .31)
        m.tri(stucco, p(f,left,edge,0), p(f,middle,peak,0), p(f,right,edge,0))
        m.tri(stucco, p(f,right,edge,-.31), p(f,middle,peak,-.31), p(f,left,edge,-.31))

    def vent(f, u, y, r):
        def ring(rad, i, out):
            return p(f, u+rad*cos(i*pi/6), y+rad*sin(i*pi/6), out)
        for i in range(12):
            j = i+1
            m.tri(shadow, p(f,u,y,.013), ring(r*.70,j,.013), ring(r*.70,i,.013))
            m.quad(tile_bed, ring(r*.70,i,.086), ring(r*.70,j,.086), ring(r,j,.086), ring(r,i,.086))
            m.quad(clays[0], ring(r,i,.086), ring(r,j,.086), ring(r,j,.010), ring(r,i,.010))
            m.quad(cedar, ring(r*.70,i,.010), ring(r*.70,j,.010),
                   ring(r*.70,j,.086), ring(r*.70,i,.086))

    def shutter(f, u, y, w, h):
        for direction in (-1, 1):
            x = u+direction*(w*.5+.225)
            trim(joinery, f, x, y, .045, .37, h, .075)
            for i in range(7):
                trim(joinery, f, x, y-h*.40+i*h*.13, .095, .30, .059, .065)
            for yy in (y-h*.40, y+h*.40):
                trim(iron, f, x-direction*.08, yy, .136, .16, .038, .034)

    west, east, front, back = -6.55, -1.05, -4.85, 4.92
    frontwall = face(0,front,1,0)
    rearwall = face(0,back,-1,0)
    courtwall = face(east,0,0,1)
    gardenwall = face(west,0,0,-1)
    floor = .31
    m.box(stone, ((west+east)/2,floor/2,(front+back)/2), (east-west,floor,back-front))
    for f, lo, hi, lower, upper in [
            (frontwall,west,east,
             [(-5.18,1.28,1.02,2.06,.54,"window"),(-2.44,1.28,1.02,2.06,.54,"window")],
             [(-5.13,1.35,3.54,5.75,0,"french"),(-2.47,1.35,3.54,5.75,0,"french")]),
            (courtwall,front,back,
             [(-3.52,1.03,1.12,2.30,.42,"window"),(.51,.96,floor,2.38,0,"door")],
             [(-3.46,1.13,4.28,5.70,0,"window"),(.35,1.12,4.34,5.68,0,"window"),
              (3.15,1.30,4.26,5.75,0,"window")]),
            (gardenwall,-back,-front,
             [(-3.08,1.44,.99,2.38,0,"window"),(.45,1.36,.98,2.38,0,"window"),
              (3.43,1.04,1.11,2.30,.39,"window")],
             [(-3.09,1.23,4.29,5.72,0,"window"),(-.16,1.08,4.38,5.75,0,"window"),
              (3.13,1.27,4.27,5.72,0,"window")]),
            (rearwall,-east,-west,
             [(2.50,1.23,1.06,2.42,0,"window"),(5.03,1.23,1.06,2.42,0,"window")],
             [(2.52,1.17,4.34,5.69,0,"window"),(5.09,1.17,4.34,5.69,0,"window")])]:
        wall(f,lo,hi,floor,3.43,lower)
        wall(f,lo,hi,3.43,6.24,upper)
    shutter(courtwall,3.15,5.0,1.30,1.46)
    shutter(gardenwall,-.16,5.07,1.08,1.39)
    for x in (west,east):
        m.box(walnut,(x,6.268,(front+back)/2),(.18,.086,back-front))
    gable(frontwall,west,east,6.24,6.29,7.64)
    gable(rearwall,-east,-west,6.24,6.29,7.64)
    for f, u in ((frontwall,-3.8),(rearwall,3.8)):
        for du,dy in ((-.17,0),(.17,0),(0,.27)):
            vent(f,u+du,6.68+dy,.141)

    # The low wing turns across the back of the court. Both ends of the loggia are open.
    end_x, loggia_z, room_z = 6.16, -.55, 1.43
    wing_lo, wing_hi = east, end_x
    mid = (wing_lo+wing_hi)/2
    pitch = (wing_hi-wing_lo)/3
    bays = [mid-pitch, mid, mid+pitch]
    arcade = face(0,loggia_z,1,0)
    entry = face(0,room_z,1,0)
    endwall = face(end_x,0,0,1)
    m.box(stone, (mid,.145,(loggia_z+back)/2), (wing_hi-wing_lo,.29,back-loggia_z))
    m.box(patio[0], (mid,.30,(loggia_z+room_z)/2),
          (wing_hi-wing_lo,.04,room_z-loggia_z+.13))
    wall(arcade,wing_lo,wing_hi,.31,3.43,
         [(u,1.98,.31,1.98,.96,"passage") for u in bays],depth=.38)
    wall(endwall,loggia_z,back,.31,3.43,
         [(.57,1.42,.31,2.04,.73,"passage"),(3.12,1.65,1.02,2.44,0,"window")])
    wall(entry,wing_lo,wing_hi,.31,3.43,
         [(bays[0],1.13,1.08,2.42,0,"window"),(mid,1.27,.31,2.10,.59,"door"),
          (bays[2],1.23,.99,2.38,0,"window")],mat=ochre)
    wall(rearwall,-end_x,-east,.31,3.43,
         [(-4.83,1.12,1.12,2.37,0,"window"),(-2.54,.99,.31,2.46,0,"door"),
          (-.04,1.30,1.02,2.42,0,"window")])
    gable(endwall,loggia_z,back,3.43,3.47,4.635)
    for z in (1.96,2.29):
        vent(endwall,z,3.88,.127)
    shutter(endwall,3.12,1.74,1.65,1.43)
    for i in range(12):
        x = west+.23+i*.45
        if x <= east:
            m.box(walnut,(x,3.095,front-.65),(.115,.19,1.45))
    for i in range(12):
        x = wing_lo+.30+i*.60
        m.box(walnut,(x,3.415,.54),(.102,.13,2.19))
    m.box(cedar,(mid,3.49,.53),(wing_hi-wing_lo,.10,2.26))

    # Balcony joists land on triangular timber consoles. The front rail has cut balusters.
    deck_z = -6.12
    m.box(walnut,(-3.80,3.29,(front+deck_z)/2),(5.27,.22,front-deck_z+.10))
    m.box(cedar,(-3.80,3.45,(front+deck_z)/2),(5.31,.10,front-deck_z+.14))
    for x in (-6.22,-4.59,-3.01,-1.38):
        m.box(walnut,(x,2.94,front-.082),(.18,.65,.16))
        m.beam(cedar,(x,2.72,front-.12),(x,3.20,deck_z+.20),.164,.188)
    for x in (-6.28,-1.32):
        m.box(walnut,(x,4.87,deck_z+.07),(.19,2.75,.19))
        m.box(cedar,(x,3.64,deck_z+.07),(.237,.25,.237))
        m.box(cedar,(x,6.09,deck_z+.07),(.31,.14,.29))
        d = 1 if x < -3 else -1
        m.beam(cedar,(x,5.73,deck_z+.07),(x+d*.49,6.17,deck_z+.07),.13,.14)
        m.beam(cedar,(x,5.76,deck_z+.07),(x,6.18,deck_z+.52),.12,.14)
        for y in (3.69,4.45):
            m.box(walnut,(x,y,(deck_z+front)/2),(.12,.10,front-deck_z))
        for i in range(1,6):
            m.box(cedar,(x,4.05,deck_z+i*.225),(.060,.72,.070))
    m.box(walnut,(-3.8,6.225,deck_z+.07),(5.53,.20,.205))
    m.box(walnut,(-3.8,3.70,deck_z+.065),(4.96,.14,.126))
    m.box(walnut,(-3.8,4.47,deck_z+.065),(5.04,.12,.15))
    baluster_half = [(.052,3.74),(.052,3.85),(.031,3.91),(.078,4.04),
                     (.055,4.12),(.031,4.19),(.052,4.34),(.052,4.42)]
    for i in range(18):
        x = -6.06+i*.266
        outline = [(x+w,y) for w,y in baluster_half]
        outline.extend((x-w,y) for w,y in reversed(baluster_half))
        m.profile(cedar,outline,deck_z+.030,deck_z+.102)

    # A battered fireplace climbs the courtyard elevation and finishes in an open vented hood.
    cz = -1.66
    def stack_ring(x_tail, x_nose, half, y):
        return [(x_tail,y,cz-half),(x_tail,y,cz+half),(x_nose,y,cz+half),(x_nose,y,cz-half)]
    rings = [stack_ring(east-.14,east+.80,1.00,.10), stack_ring(east-.14,east+.70,.94,1.98),
             stack_ring(east-.14,east+.48,.47,3.38), stack_ring(east-.12,east+.46,.43,7.42)]
    for lower, upper in zip(rings,rings[1:]):
        for j in range(4):
            i = j-1
            m.quad(stucco,lower[i],lower[j],upper[j],upper[i])
    chimney_x = east+.17
    for mat,y,w,h,d in ((clays[2],7.45,.76,.105,1.04),(stucco,7.54,.84,.105,1.12),
                        (shadow,7.605,.64,.035,.92)):
        m.box(mat,(chimney_x,y,cz),(w,h,d))
    for x in (-.29,.29):
        for z in (-.43,.43):
            m.box(clays[2],(chimney_x+x,7.76,cz+z),(.145,.31,.16))
    m.profile(clays[0],[(chimney_x-.46,7.86),(chimney_x,8.06),(chimney_x+.46,7.86),
                        (chimney_x+.46,7.96),(chimney_x,8.18),(chimney_x-.46,7.96)],
              cz-.62,cz+.62)

    def barrel(material, start, end, tangent, rad0, rad1, h0, h1, lip=True):
        tx, tz = tangent
        def curve(origin, radius, height):
            return [(origin[0]-tx*radius*cos(i*pi/5),origin[1]+height*sin(i*pi/5),
                     origin[2]-tz*radius*cos(i*pi/5)) for i in range(6)]
        near, far = curve(start,rad0,h0), curve(end,rad1,h1)
        inside = curve(start,rad0-.018,h0-.021) if lip else []
        for i in range(5):
            m.quad(material,near[i],near[i+1],far[i+1],far[i])
            if lip:
                m.quad(material,near[i],inside[i],inside[i+1],near[i+1])

    def roof(x0, z0, x1, z1, half, eave, rise):
        length = hypot(x1-x0,z1-z0)
        tx,tz = (x1-x0)/length,(z1-z0)/length
        def roof_p(t, q, y):
            return x0+tx*t+tz*q,y,z0+tz*t-tx*q
        lanes = round(length/.37)
        courses = round(hypot(half,rise)/.57)
        for side in (-1,1):
            start_t, end_t = (0,length) if side < 0 else (length,0)
            def at(t, k, v):
                return roof_p(t,side*half*(1-k),eave+rise*k+v)
            corners = [at(start_t,0,0),at(end_t,0,0),at(end_t,1,0),at(start_t,1,0)]
            below = [(x,y-.13,z) for x,y,z in corners]
            m.quad(tile_bed,*corners)
            m.quad(cedar,*reversed(below))
            for j in range(4):
                i = j-1
                m.quad(walnut,corners[i],below[i],below[j],corners[j])
            tangent = (-side*tx,-side*tz)
            for lane in range(lanes):
                t = (lane+.5)*length/lanes
                for course in range(courses):
                    k0 = (course-.055)/courses
                    k1 = min(1,(course+1.04)/courses)
                    mat = clays[(3*lane+course+lane//4+course//3)%4]
                    barrel(mat,at(t,k0,.008),at(t,k1,.008),tangent,.119,.098,.109,.081,
                           lip=course == 0)
            tail_count = round(length/.62)
            for i in range(tail_count):
                t = (i+.5)*length/tail_count
                m.beam(walnut,at(t,.010,-.16),at(t,.155,-.16),.104,.094)
        # A continuous clay bed closes the channels below the overlapping ridge caps.
        m.beam(tile_bed, roof_p(.006,0,eave+rise), roof_p(length+.009,0,eave+rise), .22, .164)
        caps = round(length/.48)
        for i in range(caps):
            t = i*length/caps
            barrel(clays[(i//3+i)%4],roof_p(t,0,eave+rise+.015),
                   roof_p((i+1)*length/caps+.022,0,eave+rise+.015),
                   (-tz,tx),.186,.161,.143,.115,lip=i == 0)

    roof(-3.8,-6.32,-3.8,5.28,3.12,6.24,1.53)
    roof(-1.16,2.185,6.52,2.185,3.06,3.43,1.32)
    for x in (-6.38,-1.22):
        m.beam(walnut,(x,6.32,deck_z+.07),(-3.8,7.56,deck_z+.07),.14,.135)

    # The patio belongs to the house. Its open southern edge leads directly to the tile steps.
    court = [(east,-4.82),(5.55,-4.82),(end_x,-4.21),(end_x,-.54),(east,-.54)]
    m.prism(grout,court,0,.112)
    for row in range(7):
        z0 = -4.79+row*.602
        z1 = min(-.57,z0+.586)
        x0 = east+.024
        while x0 < end_x-.03:
            offset = .416 if row % 2 and x0 < east+.04 else .828
            x1 = min(end_x-.026,x0+offset)
            def cut(z):
                return min(end_x-.026,5.55+(z+4.82)-.020)
            a,b = min(x1,cut(z0)),min(x1,cut(z1))
            mat = patio[(row+int((x0-east)*2))%3]
            if a > x0+.012:
                m.quad(mat,(x0,.117,z0),(x0,.117,z1),(b,.117,z1),(a,.117,z0))
            elif b > x0+.012:
                m.tri(mat,(x0,.117,z0+x0-a),(x0,.117,z1),(b,.117,z1))
            x0 = x1+.016
    step_front = -.91
    m.box(stone,(mid,.164,(step_front+loggia_z)/2),(2.14,.104,loggia_z-step_front+.04))
    m.box(clays[0],(mid,.236,(step_front+loggia_z)/2),(2.21,.048,loggia_z-step_front+.07))
    stepface = face(mid,loggia_z-.076,1,0)
    doorstep = face(mid,room_z-.49,1,0)
    def tile_band(f, width, count, y, height, floor_panel=False):
        def paint(u, v, lift):
            if floor_panel:
                return p(f,u,y+lift,v)
            return p(f,u,y+v,lift)
        def motif(mat, u, lo, hi, a, b, level):
            points = [paint(u+lo,a,level),paint(u+lo,b,level),
                      paint(u+hi,b,level),paint(u+hi,a,level)]
            m.quad(mat,*(reversed(points) if floor_panel else points))
        pitch_tile = width/count
        for i in range(count):
            u = (i+.5)*pitch_tile-width/2
            half = pitch_tile/2-.008
            motif(ivory,u,-half,half,-height/2,height/2,.006)
            pts = [paint(u-half*.89,0,.009),paint(u,height*.45,.009),
                   paint(u+half*.89,0,.009),paint(u,-height*.45,.009)]
            m.quad(cobalt,*(reversed(pts) if floor_panel else pts))
            motif(amber,u,-half*.18,half*.18,-height*.105,height*.105,.012)
    tile_band(stepface,2.07,10,.285,.110)
    tile_band(doorstep,1.63,7,.326,.56,True)
    tile_band(face(mid,-.22,1,0),1.80,6,.323,.32,True)
    for f, u in ((entry,mid-.88),(entry,mid+.88)):
        m.beam(iron,p(f,u,2.38,.014),p(f,u,2.38,.32),.044)
        m.cyl(iron,p(f,u,2.28,.27),.127,.12,6,.059)
        m.cyl(lamplight,p(f,u,2.11,.27),.092,.23,6,.124)
        m.cyl(iron,p(f,u,1.97,.27),.057,.069,6,.101)
        for side in (-1,1):
            m.beam(iron,p(f,u+side*.076,2.00,.31),p(f,u+side*.099,2.23,.31),.018)
    trim(cobalt,entry,bays[2]-.87,1.97,.018,.32,.23,.055)
    m.sign("214",p(entry,bays[2]-.87,1.97,.052),.24,.14,color="#f7e1ae")
    m.box(stone,(2.54,.10,5.27),(1.24,.20,.78))
    m.box(patio[0],(2.54,.25,5.11),(1.26,.10,.46))

    # A built-in banco and a single blue agave occupy the outer edge of the otherwise clear court.
    m.box(stucco,(5.94,.425,-2.36),(.38,.62,2.96))
    m.box(tile_bed,(5.93,.77,-2.36),(.46,.090,3.04))
    m.box(ochre,(5.56,.285,-2.35),(.46,.34,2.54))
    m.box(patio[1],(5.53,.47,-2.35),(.57,.085,2.63))
    px,pz = 5.37,-4.08
    m.cyl(clays[2],(px,.33,pz),.228,.42,16,.385)
    m.cyl(clays[0],(px,.63,pz),.385,.18,16,.329)
    m.cyl(cobalt,(px,.738,pz),.357,.063,16)
    m.cyl(shadow,(px,.77,pz),.301,.018,16)
    for i in range(18):
        theta = i*2.400
        dx,dz = cos(theta),sin(theta)
        tall = i % 3 == 0
        reach, h = (.28,.72) if tall else (.43+.037*(i%4),.35+.073*(i%4))
        root = (px,.759,pz)
        ridge = (px+dx*reach*.52,.79+h*.35,pz+dz*reach*.52)
        left = (ridge[0]-.078*dz,ridge[1]-.041,ridge[2]+.078*dx)
        right = (ridge[0]+.078*dz,ridge[1]-.041,ridge[2]-.078*dx)
        tip = (px+dx*reach,.77+h,pz+dz*reach)
        slim = (ridge[0],ridge[1]-.069,ridge[2])
        for a,b,c in ((root,ridge,left),(left,ridge,tip),(root,right,ridge),(right,tip,ridge)):
            m.tri(agave if i%3 else agave_light,a,b,c)
            underside = tuple(slim if vertex == ridge else vertex for vertex in (c,b,a))
            m.tri(agave_light if i%3 else agave,*underside)
