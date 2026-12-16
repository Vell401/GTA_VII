"""Corte Mirto, three storeys around a garden path to the back lane."""
from math import atan2, cos, degrees, pi, sin, tau
from pathlib import Path


TITLE = "Жилой двор Corte Mirto"
CATEGORY = "Жильё"


def build(m):
    stucco = m.mat("Mirto sun-bleached yellow", "#f2cd84", .89, finish="plaster")
    ochre = m.mat("Ochre dado", "#c89258", .88, finish="plaster")
    chalk = m.mat("Cream lime trim", "#f7e8c7", .84, finish="plaster")
    concrete = m.mat("Mirto buff concrete", "#c9b99f", .91, finish="concrete")
    mortar = m.mat("Cotto joints", "#917961", .93)
    clay = [m.mat("Mirto cotto " + str(i), colour, .82) for i, colour in enumerate(
        ("#a85238", "#be6542", "#cf7950", "#b86142"))]
    wood = m.mat("Sun-darkened timber", "#754734", .71, finish="wood")
    cedar = m.mat("Cedar doors", "#ad724b", .68, finish="wood")
    frame = m.mat("Myrtle green paint", "#345c54", .54, .12)
    iron = m.mat("Blackened steel", "#373f3d", .48, .46)
    picket = m.mat("Mirto railing bars", "#373f3d", .48, .46, double_sided=True)
    alloy = m.mat("Old aluminium", "#afa794", .45, .47)
    glass = [m.mat("Mirto sash " + str(i), colour, .22, .25) for i, colour in enumerate(
        ("#49646a", "#638288", "#587678"))]
    linen = m.mat("Oat linen", "#e7d4af", .93, double_sided=True)
    sage = m.mat("Mint canvas", "#7ea598", .84, double_sided=True)
    coral = m.mat("Geranium red", "#d65843", .83, double_sided=True)
    light = m.mat("Porch lamp", "#ffe4ae", .32, emission=.55)
    soil = m.mat("Potting earth", "#574232", .97)
    greens = [m.mat("Mirto leaves " + str(i), c, .78, double_sided=True) for i, c in enumerate(
        ("#3f6b4c", "#83994e", "#66926e"))]
    frond = m.cutout("Courtyard date fronds", Path("assets/landscape/date_frond.png"))

    # Facade coordinates run along each wall and out toward the street or garden.
    def face(x, z, tx, tz):
        return x, z, tx, tz, degrees(atan2(-tz, tx))

    def p(f, u, y, out):
        x, z, tx, tz, _ = f
        return x + u*tx + out*tz, y, z + u*tz - out*tx

    def box(f, mat, u, y, out, w, h, depth):
        m.box(mat, p(f, u, y, out), (w, h, depth), f[4])

    def panel(f, mat, a, b, low, high, out):
        m.quad(mat, p(f,a,low,out), p(f,a,high,out), p(f,b,high,out), p(f,b,low,out))

    def lamp(f, u, y):
        box(f,iron,u,y,.041,.14,.27,.11)
        box(f,light,u,y,.143,.15,.25,.125)
        for dy in (-.14,.14):
            box(f,iron,u,y+dy,.125,.19,.04,.205)

    def entry(f, u, lo, hi, width):
        box(f,wood,u,(lo+hi)/2,-.212,width,hi-lo,.077)
        box(f,cedar,u,(lo+hi)/2,-.163,width-.14,hi-lo-.12,.04)
        for h in (.18,.82,1.93):
            box(f,wood,u,lo+h,-.138,width-.16,.07,.044)
        box(f,glass[0],u,lo+1.39,-.134,width-.31,.86,.036)
        for d in (-.12,.12):
            box(f,wood,u+d,lo+1.39,-.10,.026,.87,.04)
        box(f,iron,u+.34,lo+.97,-.11,.08,.23,.058)
        box(f,alloy,u+.28,lo+.99,-.064,.15,.029,.052)
        box(f,concrete,u,lo-.035,.027,width+.22,.083,.46)
        box(f,frame,u,.052,.51,.89,.023,.47)
        lamp(f,u-.79,2.0)

    def window(f, u, lo, hi, width, variant, slider):
        h, r = hi-lo, width/2
        panel(f,frame,u-r,u+r,lo,hi,-.174)
        panel(f,glass[variant % 3],u-r+.063,u+r-.063,lo+.069,hi-.062,-.164)
        # A few half-drawn roller shades break up the reflection of the sky.
        if variant % 5 in (1,3):
            hem = hi - h*(.34 if variant % 5 == 1 else .58)
            panel(f,linen if variant % 2 else sage,u-r+.075,u+r-.075,hem,hi-.064,-.15)
            box(f,alloy,u,hem,-.133,width-.14,.03,.033)
        # Only the three exposed faces of each glazing bar need geometry.
        panel(f,frame,u-.032,u+.032,lo,hi,-.065)
        panel(f,frame,u-r,u+r,hi-.382,hi-.338,-.078)
        for side in (-1,1):
            x = u+.032*side
            a, b = (-.065,-.174) if side < 0 else (-.174,-.065)
            m.quad(frame,p(f,x,hi,a),p(f,x,hi,b),p(f,x,lo,b),p(f,x,lo,a))
            y = hi-.36+side*.022
            m.quad(frame,p(f,u-r,y,a),p(f,u+r,y,a),p(f,u+r,y,b),p(f,u-r,y,b))
        box(f,chalk,u,lo-.035,-.028,width+.17,.085,.38)
        if slider:
            box(f,iron,u+.105,lo+.93,-.083,.035,.28,.14)

    def floor(f, length, level, openings):
        """One plaster wall, with real reveals leading back to the joinery."""
        y0, y1 = levels[level], levels[level+1]
        left = -length/2
        for u, width, kind, variant in sorted(openings):
            lo = y0 + (.11 if kind == "entry" else .042 if kind == "slider" else .84)
            hi = y0 + (2.31 if kind == "entry" else 2.26)
            a, b = u-width/2, u+width/2
            assert left < a < b < length/2
            panel(f,stucco,left,a,y0,y1,0)
            panel(f,stucco,a,b,y0,lo,0)
            panel(f,stucco,a,b,hi,y1,0)
            for s, t in ((a,b),(b,a)):
                y = hi if s == a else lo
                v = lo if s == a else hi
                m.quad(stucco,p(f,s,y,0),p(f,s,y,-.215),p(f,s,v,-.215),p(f,s,v,0))
                m.quad(stucco,p(f,s,y,0),p(f,t,y,0),p(f,t,y,-.215),p(f,s,y,-.215))
            if kind == "entry":
                entry(f,u,lo,hi,width)
            else:
                window(f,u,lo,hi,width,variant,kind == "slider")
            left = b
        panel(f,stucco,left,length/2,y0,y1,0)
        if level == 0:
            ends = [-length/2]
            for u, width, kind, _ in sorted(openings):
                if kind == "entry":
                    ends.extend((u-width/2,u+width/2))
            ends.append(length/2)
            for a,b in zip(ends[::2],ends[1::2]):
                box(f,ochre,(a+b)/2,.195,.012,b-a,.39,.066)
                box(f,clay[1],(a+b)/2,.403,.024,b-a,.047,.09)
        elif level == 1 and f[2] != -1:
            box(f,chalk,0,y0-.13,.014,length,.11,.088)

    def shade(f, u, y, width, reach):
        # Striped canvas on two simple steel stays, with a folded valance.
        for side in (-1,1):
            end = u + side*(width/2-.075)
            m.beam(iron,p(f,end,y-.83,.012),p(f,end,y-.39,reach-.04),.033)
        for i in range(13):
            a = u-width/2 + i*width/13
            b = a + width/13
            mat = sage if i % 2 == 0 else linen
            m.quad(mat,p(f,a,y,.012),p(f,b,y,.012),p(f,b,y-.36,reach),p(f,a,y-.36,reach))
            panel(f,mat,a,b,y-.49,y-.36,reach)

    def rosette(pos, size, seed):
        x,y,z = pos
        for j in range(9):
            angle = j*2.4 + seed
            dx, dz = cos(angle), sin(angle)
            r = (.43 + .12*(j%5))*size
            h = (.98 - .14*(j%5))*size
            mid = (x+.47*r*dx, y+.71*h, z+.47*r*dz)
            tip = (x+r*dx,y+h,z+r*dz)
            for side in (-1,1):
                d = side*.12*size
                edge = (mid[0]-d*dz,mid[1]-.085*size,mid[2]+d*dx)
                m.tri(greens[(j+seed)%3],pos,mid,edge)
                m.tri(greens[(j+1+seed)%3],edge,mid,tip)

    def pot(pos, seed):
        x,y,z = pos
        for i in range(8):
            def at(k, r, h):
                return x+r*cos(k*pi/4),y+h,z+r*sin(k*pi/4)
            for mat,r0,r1,h0,h1 in ((clay[1],.14,.202,0,.29),(clay[2],.202,.22,.29,.37)):
                m.quad(mat,at(i,r0,h0),at(i,r1,h1),at(i+1,r1,h1),at(i+1,r0,h0))
            m.tri(soil,at(i,.22,.37),(x,y+.37,z),at(i+1,.22,.37))
        rosette((x,y+.37,z),.43,seed)

    def balcony(f, u, base, width, variant):
        def bar(x, v):
            # Crossed strips preserve the thin iron silhouette at grazing angles.
            for d in (-.011,.011):
                m.quad(picket,p(f,x-.011,base+.12,v-d),p(f,x-.011,base+1.01,v-d),
                       p(f,x+.011,base+1.01,v+d),p(f,x+.011,base+.12,v+d))
        r, edge = width/2-.084, 1.125
        box(f,wood,u,base-.17,.597,width-.08,.175,1.22)
        box(f,chalk,u,base-.05,.59,width,.108,1.27)
        for s in (-1,1):
            x = u + r*s
            box(f,wood,x,base-.45,.079,.12,.58,.164)
            m.beam(wood,p(f,x,base-.705,.108),p(f,x,base-.227,.93),.11,.129)
            for v in (.048,edge):
                box(f,frame,x,base+.52,v,.067,1.04,.067)
            for h in (.115,1.013):
                box(f,frame,x,base+h,edge/2,.055,.064,edge)
            for k in range(1,7):
                bar(x,k*edge/7)
        for h in (.115,1.013):
            box(f,frame,u,base+h,edge,2*r+.1,.071,.074)
        count = round(r/.08)*2
        for j in range(1,count):
            if j == count//2:
                box(f,frame,u,base+.51,edge,.052,1.02,.036)
            else:
                bar(u-r+j*2*r/count,edge)
        pot(p(f,u-r+.27,base,.73),variant)
        if variant % 3 == 0:
            # A blanket dries across the handrail.
            for i in range(7):
                a = u+.04+.121*i
                b = a+.121
                cloth = linen if i in (1,5) else coral if variant % 2 else sage
                panel(f,cloth,a,b,base+.35,base+1.064,edge+.057)
                panel(f,cloth,a,b,base+.63,base+1.064,edge-.071)
                m.quad(cloth,p(f,a,base+1.064,edge+.057),p(f,a,base+1.064,edge-.071),
                       p(f,b,base+1.064,edge-.071),p(f,b,base+1.064,edge+.057))
        elif variant % 3 == 1:
            box(f,clay[1],u+.35,base+.72,edge+.133,1.18,.234,.25)
            box(f,soil,u+.35,base+.845,edge+.133,1.10,.021,.205)
            for dx in (-.44,.44):
                box(f,iron,u+.35+dx,base+.61,edge+.102,.05,.058,.32)
            for j in range(4):
                rosette(p(f,u-.09+.286*j,base+.85,edge+.133),.255,j+variant)
        else:
            x = u + r - .37
            for d in (-.19,.19):
                for v in (.30,.70):
                    box(f,iron,x+d,base+.21,v,.031,.42,.031)
                box(f,iron,x+d,base+.65,.30,.03,.47,.03)
            box(f,cedar,x,base+.435,.5,.49,.048,.46)
            box(f,cedar,x,base+.786,.298,.49,.15,.046)
            m.cyl(frame,p(f,x-.64,base+.32,.53),.046,.64,8)
            m.cyl(frame,p(f,x-.64,base+.63,.53),.293,.056,12)

    def roof(x, z, width, length):
        # Four tile fields meet along covered hips. Each barrel stops at its hip.
        a, b = width/2+.39, length/2+.39
        eave, rise = 9.195, 1.065
        m.box(wood,(x,9.13,z),(2*a,.13,2*b))
        for f, half in ((face(x,z-b,1,0),a), (face(x,z+b,-1,0),a),
                        (face(x-a,z,0,-1),b), (face(x+a,z,0,1),b)):
            def at(u, distance, lift=0):
                return p(f,u,eave+rise*distance/a+lift,-distance)
            if half == a:
                m.tri(clay[0],at(-a,0),at(0,a),at(a,0))
            else:
                m.quad(clay[0],at(-half,0),at(a-half,a),at(half-a,a),at(half,0))
            count = round(2*half/.286)
            for i in range(count):
                u = (2*(i+.5)/count-1)*half
                mat = clay[1+(i*5+i//3+i//7)%3]
                ring = [(-.101,0),(-.052,.079),(.052,.079),(.101,0)]
                for (d0,h0),(d1,h1) in zip(ring,ring[1:]):
                    u0,u1 = u+d0,u+d1
                    m.quad(mat,at(u0,-.031,h0),at(u0,min(half-abs(u0),a),h0),
                           at(u1,min(half-abs(u1),a),h1),at(u1,-.031,h1))
                m.quad(clay[0],*(at(u+d,-.031,h) for d,h in ring))
            if half == a:
                for s in (-1,1):
                    m.beam(clay[1],at(s*a,0,.055),at(0,a,.063),.216,.138)
        m.beam(clay[2],(x,eave+rise+.061,z+a-b),(x,eave+rise+.061,z+b-a),.28,.16)
        # Paired vent stacks are set into the rear slope.
        for dz in (0,.43):
            pos = x-.94,z+b-3.1+dz
            m.cyl(alloy,(pos[0],10.18,pos[1]),.11,.84,10)
            m.cyl(iron,(pos[0],10.59,pos[1]),.165,.09,10,.097)

    def drain(f, u):
        m.cyl(wood,p(f,u,4.59,.094),.057,8.99,8)
        for h in (.28,3.47,6.43,8.75):
            box(f,iron,u,h,.082,.15,.058,.172)
        m.beam(wood,p(f,u,.17,.093),p(f,u,.105,.271),.114)

    def cooler(f, u, base):
        box(f,alloy,u,base+.92,.113,.72,.43,.475)
        box(f,iron,u,base+.92,.352,.63,.314,.03)
        for i in range(5):
            box(f,alloy,u,base+.817+i*.052,.38,.625,.023,.038)
        for s in (-1,1):
            m.beam(iron,p(f,u+.26*s,base+.45,0),p(f,u+.26*s,base+.72,.28),.046)

    levels = (0,3.18,6.17,9.12)
    inner, outer, rear = 4.52,10.46,8.44
    loggia, doors = 1.65,3.54
    width = outer-inner
    # Offset street ends open up the view toward the arcade from the sidewalk.
    for side, front in ((-1,-7.78),(1,-6.68)):
        cx, cz = side*(outer+inner)/2,(rear+front)/2
        length = rear-front
        street = face(cx,front,1,0)
        back = face(cx,rear,-1,0)
        outside = face(side*outer,cz,0,side)
        court = face(side*inner,(front+loggia)/2,0,-side)
        roof(cx,cz,width,length)
        drain(street,side*2.675)
        drain(outside,length/2-.275)
        for level, base in enumerate(levels[:-1]):
            seed = 4+side+level
            if level == 0 or (side == 1 and level == 2):
                openings = [(-1.10*side,2.1,"sash",seed),(1.39*side,1.23,"sash",seed+3)]
                if level or side == 1:
                    shade(street,-1.10*side,base+2.46,2.52,.724)
            else:
                openings = [(-.23*side,2.40,"slider",seed)]
                balcony(street,-.23*side,base,3.83 if side < 0 else 4.42,seed)
            floor(street,width,level,openings)
            floor(back,width,level,[(-1.34,1.63,"sash",seed+2),(1.28,1.49,"sash",seed)])
            gaps = [(.39,1.75),(.188,1.39),(0,.93),(-.188,1.55),(-.39,1.86)]
            floor(outside,length,level,[(t*length,w,"sash",seed*3+i) for i,(t,w) in enumerate(gaps)])
            if level:
                shade(outside,side*length*.39,base+2.465,2.13,.575)
                cooler(outside,-side*length*(.188 if level == 1 else .39),base)
            gap = (loggia-front)*.32
            inside = [(0,1.105,"entry",0)] if not level else [(0,1.08,"sash",seed+3)]
            for sign in (-1,1):
                u = sign*gap
                slider = level and (side < 0 or sign == 1)
                inside.append((u,1.63,"slider" if slider else "sash",seed+sign))
                if slider:
                    balcony(court,u,base,2.515,seed-sign)
            floor(court,loggia-front,level,inside)
        drain(court,side*((loggia-front)/2-.28))
        box(court,stucco,-side*((loggia-front)/2+(doors-loggia)/2),1.5,-.13,
            doors-loggia,3,.26)
        for j in range(2):
            box(street,wood,0,8.90+j*.08,.046,4.76+.18*j,.081,.15+.056*j)

    def arcade(z, back, arches):
        """Solid spandrels over open, round-headed passageways."""
        begin, end = (z-.34,z) if back else (z,z+.34)
        face_z = end if back else begin
        f = face(0,face_z,-1 if back else 1,0)
        spring, height = 1.99, 2.99
        left = -inner
        for x, r, rise in arches:
            def curve(inc):
                return [(x-(r+inc)*cos(i*pi/16),spring+(rise+inc)*sin(i*pi/16)) for i in range(17)]
            edge = curve(0)
            m.profile(stucco,edge+[(x+r,height),(x-r,height)],begin,end)
            m.profile(chalk,edge+curve(.118)[::-1],face_z if back else face_z-.063,
                      face_z+.063 if back else face_z)
            m.box(stucco,((left+x-r)/2,height/2,(begin+end)/2),(x-r-left,height,end-begin))
            left = x+r
            for s in (-1,1):
                u = (x+s*(r+.059))*(-1 if back else 1)
                box(f,chalk,u,spring/2,.029,.118,spring,.065)
                box(f,chalk,u+s*(-1 if back else 1)*.025,spring-.03,.048,.215,.102,.127)
        m.box(stucco,((left+inner)/2,height/2,(begin+end)/2),(inner-left,height,end-begin))

    # The covered middle bay continues all the way through to the lane.
    arcade(loggia,False,[(-2.976,1.11,.72),(0,1.345,.8),(2.976,1.11,.72)])
    arcade(rear,True,[(0,1.345,.8)])
    m.box(chalk,(0,3.085,(loggia+rear)/2),(2*inner,.19,rear-loggia))
    for side in (-1,1):
        x = side*2.97
        f = face(x,doors,1,0)
        floor(f,3.10,0,[(0,1.17,"entry",0)])
        box(f,frame,.887,1.81,.033,.385,.25,.068)
        m.sign("A" if side < 0 else "B",p(f,.887,1.81,.075),.17,.168)
        tunnel = face(side*1.42,(doors+rear-.34)/2,0,-side)
        run = rear-.34-doors
        box(tunnel,chalk,0,1.496,-.13,run,2.992,.26)
        box(tunnel,ochre,0,.275,.014,run,.55,.054)
        lamp(tunnel,0,2.234)
        # A bank of small metal mailboxes on the sheltered return wall.
        boxes = face(side*inner,(doors+loggia+.34)/2,0,-side)
        box(boxes,iron,0,1.335,.07,.87,.727,.16)
        for i in (-1,0,1):
            for j in (-1,0,1):
                box(boxes,alloy,i*.281,1.335+j*.236,.166,.265,.213,.047)
                box(boxes,iron,i*.281,1.38+j*.236,.194,.194,.031,.022)
    for y, z in ((2.93,2.716),(2.93,7.63)):
        m.cyl(iron,(0,y,z),.22,.13,12)
        m.cyl(light,(0,y-.098,z),.162,.09,12,.19)

    middle = face(0,loggia,1,0)
    lane = face(0,rear,-1,0)
    box(lane,chalk,0,levels[1]-.13,.014,outer*2,.11,.088)
    for level in (1,2):
        floor(middle,inner*2,level,[(-2.83,1.69,"sash",level+3),
                                    (0,1.84,"slider" if level == 2 else "sash",level),
                                    (2.83,1.69,"sash",level+1)])
        floor(lane,inner*2,level,[(2.83*i,1.62,"sash",level*3+i) for i in (-1,0,1)])
    balcony(middle,0,levels[2],2.985,3)
    for s in (-1,1):
        for level in range(3):
            y = levels[level]
            if not level:
                box(lane,ochre,s*2.971,.208,.016,3.10,.416,.083)
                box(lane,iron,s*2.96,2.228,.015,1.07,.536,.06)
                for j in range(5):
                    box(lane,frame,s*2.96,2.04+j*.094,.049,1.01,.058,.097)
            else:
                box(middle,chalk,s*2.83,y+2.34,.062,1.97,.13,.224)
    m.box(concrete,(0,9.016,(loggia+rear)/2),(2*inner,.208,rear-loggia))
    box(lane,chalk,0,9.165,-.095,inner*2,.222,.31)
    box(lane,clay[0],0,9.302,-.095,inner*2,.066,.358)
    # A low stepped parapet carries the original hand-painted court name.
    crown = [(-inner,9.12),(inner,9.12),(inner,9.25),(2.53,9.25),(2.53,9.5),
             (1.87,9.5),(1.87,9.89),(-1.87,9.89),(-1.87,9.5),(-2.53,9.5),
             (-2.53,9.25),(-inner,9.25)]
    m.profile(stucco,crown,loggia,loggia+.31)
    for a,b,y in ((-1.94,1.94,9.89),(-2.58,-1.87,9.5),(1.87,2.58,9.5),
                  (-inner,-2.53,9.25),(2.53,inner,9.25)):
        box(middle,clay[1],(a+b)/2,y+.04,-.15,b-a,.08,.428)
    m.sign("CORTE MIRTO",p(middle,0,9.453,.016),3.12,.376,color="#32584f")

    # A level spine from sidewalk to lane. All expansion joints are flush and
    # the 35 mm lift feathers back into the ground beyond the two entrances.
    grade = .035

    def paving(mat, x0, x1, z0, z1, y0=grade, y1=grade):
        m.quad(mat,(x0,y0,z0),(x0,y1,z1),(x1,y1,z1),(x1,y0,z0))

    start, stop = -8.73,8.52
    paving(concrete,-inner,inner,start-.26,start,0,grade)
    paving(mortar,-1.42,1.42,stop,stop+.26,grade,0)
    for a,b in ((-inner,-1.42),(1.42,inner)):
        paving(concrete,a,b,start,doors)
    for a,b in ((-1.42,-1.21),(1.21,1.42)):
        for i in range(45):
            z = start+(stop-start)*i/45
            paving(clay[1+(i+i//3)%3],a,b,z,z+(stop-start)/45)
    for i in range(15):
        z = start+(stop-start)*i/15
        end = start+(stop-start)*(i+1)/15
        paving(mortar,-1.21,1.21,z,z+.016)
        paving(concrete,-1.21,1.21,z+.016,end)
    for x in (-inner,inner):
        ends = [(x,0,start-.26),(x,grade,start),(x,grade,doors),(x,0,doors)]
        m.quad(concrete,*(ends if x>0 else reversed(ends)))

    def garden(x,z,w,d):
        m.box(ochre,(x,.135,z),(w,.21,d))
        m.box(chalk,(x,.247,z),(w+.056,.086,d+.056))
        m.box(soil,(x,.286,z),(w-.206,.038,d-.206))

    def date_palm(x,z,top,reach):
        # A low crown clears the path and leaves the upper windows visible.
        height = top-.30
        m.cyl(wood,(x,.30+height/2,z),.106*reach,height,10,.072*reach)
        for i in range(6):
            r = (.110-.005*i)*reach
            m.cyl(cedar,(x,.32+height*(i+.22)/6,z),r,.116,8,r*.85)
        for i in range(18):
            angle = i*2.4
            dx,dz = cos(angle),sin(angle)
            radius = reach*(.98-.015*i)
            def at(k,side):
                offset = side*radius*.32
                y = top + reach*(.96*k-(1.57-.082*i)*k*k-.073*abs(side))
                return x+dx*radius*k-dz*offset,y,z+dz*radius*k+dx*offset
            # Keep leaf facets under the architectural collider's area cutoff.
            pieces = 10 if i < 6 and reach > 1.3 else 7
            for j in range(pieces):
                a,b = j/pieces,(j+1)/pieces
                for l,r in ((-1,0),(0,1)):
                    m._face(frond,(at(a,l),at(b,l),at(b,r),at(a,r)),
                            (((l+1)/2,1-a),((l+1)/2,1-b),((r+1)/2,1-b),((r+1)/2,1-a)))

    for s in (-1,1):
        x = s*2.397
        garden(x,-6.31,1.37,4.12)
        for i in range(7):
            rosette((x+.25*(-1)**i,.295,-7.94+.54*i),.47+.137*(i%3),i+s)
        garden(x,.595,1.66,.86)
        for i in range(4):
            rosette((x-.59+.389*i,.296,.627),.49-.084*(i%2),i)
        if s == -1:
            for dx in (-.556,.556):
                m.box(iron,(x+dx,.247,-.104),(.09,.43,.377))
            for j in range(4):
                m.box(cedar,(x,.471,-.308+.132*j),(1.74,.073,.114))
        else:
            pot((x-.285,grade,-.385),2)
            pot((x+.18,grade,-.59),1)
    date_palm(2.27,-7.253,4.82,1.57)
    date_palm(-2.39,-5.22,1.59,1.17)
