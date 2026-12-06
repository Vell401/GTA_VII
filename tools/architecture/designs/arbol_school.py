"""Árbol elementary school, a California courtyard campus with a hanging bell."""

from math import ceil, cos, dist, pi, sin, tau
from random import Random


TITLE = "Школа Árbol"
CATEGORY = "Общественное здание"


def build(m):
    stucco = m.mat("Warm classroom stucco", "#e7d6b7", .85, finish="plaster")
    cast = m.mat("Sand aggregate concrete", "#c5b59c", .84, finish="concrete")
    paving = m.mat("Oyster shell paving", "#d9cdb6", .80, finish="concrete")
    joint = m.mat("Paving score", "#a99c86", .83)
    clay = m.mat("Ironspot ochre brick", "#bd7952", .78, finish="brick")
    roof = m.mat("Eucalyptus standing seam", "#78938c", .52, .29)
    hem = m.mat("Sea grey folded metal", "#91aaa0", .43, .39)
    steel = m.mat("Bottle green steel", "#2f504e", .46, .35)
    fir = m.mat("Oiled Douglas fir", "#b38556", .66, finish="wood")
    maple = m.mat("Golden maple plywood", "#d2ad79", .68, finish="wood")
    bronze = m.mat("Cast school bell", "#bc8c49", .38, .68)
    patina = m.mat("Aged bronze returns", "#785a39", .49, .48)
    metal = m.mat("Brushed aluminium", "#aeb7af", .33, .63)
    clear = m.mat("Clear teaching room glass", "#a0c1bb", .19, .10, alpha=.19)
    transom = m.mat("Pale green clerestory", "#9ebdb6", .25, .17, alpha=.48)
    shade = m.mat("Shaded wire glass", "#72938d", .27, .16)
    chalk = m.mat("School board enamel", "#365952", .67)
    ivory = m.mat("Chalk and sign enamel", "#f0e2c6", .70)
    vermilion = m.mat("California poppy enamel", "#cc6646", .52, .11)
    ochre = m.mat("Golden ochre enamel", "#dea64b", .58, .08)
    blue = m.mat("Pool blue enamel", "#437d97", .54, .12)
    fern = m.mat("Sage green enamel", "#83a182", .62)
    lamp = m.mat("Opal schoolhouse lights", "#ffe4b2", .42, emission=.38)
    floor = .16

    def box(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2),
              (x1-x0, y1-y0, z1-z0))

    def shell(top, bottom, surface, lining, edge, edges=None):
        # A convex, positively wound XZ ring. Top and underside can have different falls.
        n = len(top)
        for i in range(1, n-1):
            m.tri(surface, top[0], top[i+1], top[i])
            m.tri(lining, bottom[0], bottom[i], bottom[i+1])
        for i in range(n) if edges is None else edges:
            j = (i+1) % n
            m.quad(edge, bottom[i], top[i], top[j], bottom[j])

    def roof_slab(ring, thickness, surface=roof, lining=fir, edge=hem, edges=None):
        shell(ring, [(x, y-thickness, z) for x, y, z in ring], surface, lining, edge, edges)

    apron = [(-16.94,-10.72), (-8.57,-10.72), (-8.57,-11.05), (-3.50,-11.05),
             (-3.50,-12.12), (2.49,-12.12), (2.49,-9.94), (4.49,-9.94),
             (6.67,-7.27), (6.67,-3.72), (15.08,-3.72), (17.45,-1.37),
             (17.45,11.87), (-14.86,11.87), (-14.86,1.60), (-16.94,1.60)]
    m.prism(paving, apron, 0, floor)
    ramp = [(-3.50,.012,-15.27), (2.49,.012,-15.27),
            (2.49,floor,-12.12), (-3.50,floor,-12.12)]
    shell(ramp, [(x,0,z) for x,y,z in ramp], paving, cast, cast)
    # Score the joints on the arrival strip and continue them towards the sheltered turns.
    for z, left, right in ((-11.06,-3.49,2.47), (-8.00,-8.71,4.43),
                           (-5.76,-8.71,6.64), (-1.29,-8.71,5.93),
                           (.97,-8.71,5.93), (3.15,-13.95,5.93)):
        box(joint, left,right, floor+.001,floor+.003, z-.012,z+.012)

    def classroom(x, z, side, widths, numbers, depth, high, low):
        """Local U follows the doors. V runs from the sheltered gallery into the rooms."""
        span = sum(widths)
        yaw = -90 if side else 0

        def p(u,y,v):
            return (x-v,y,z+u) if side else (x+u,y,z+v)

        def block(mat, u0,u1, y0,y1, v0,v1):
            m.box(mat, p((u0+u1)/2,(y0+y1)/2,(v0+v1)/2),
                  (u1-u0,y1-y0,v1-v0), yaw)

        def rail(mat, a, b, w, d=None):
            m.beam(mat, p(*a), p(*b), w, d)

        def h(v):
            return high+(low-high)*v/depth

        def ring(u0,u1,v0,v1, inset):
            return [p(u,h(v)-inset,v) for u,v in
                    ((u0,v0),(u1,v0),(u1,v1),(u0,v1))]

        def divider(u0,u1):
            cap = ring(u0,u1,0,depth,.226)
            shell(cap, [(px,floor,pz) for px,y,pz in cap], stucco, stucco, stucco)

        def glass(mat, a,b, bottom,top, v, count, reverse=False):
            vertices = [p(a,bottom,v),p(a,top,v),p(b,top,v),p(b,bottom,v)]
            m.quad(mat, *(reversed(vertices) if reverse else vertices))
            for y in (bottom,top):
                block(steel,a,b,y-.032,y+.032,v-.051,v+.051)
            for k in range(count+1):
                u = a+(b-a)*k/count
                block(steel,u-.034,u+.034,bottom,top,v-.048,v+.048)

        roof_slab(ring(-.30,span+.32,-.64,depth+.34,0), .226)
        seams = ceil(span/.91)
        for j in range(seams):
            u = (j+.5)*span/seams
            rail(hem,(u,h(-.62)+.020,-.62),(u,h(depth+.32)+.020,depth+.32),.040,.038)
        block(cast,0,span,floor,.175,0,depth)
        divider(0,.22)
        divider(span-.22,span)
        start = 0
        for width, number in zip(widths,numbers):
            end = start+width
            if start:
                divider(start-.10,start+.10)
            tone = (blue,vermilion,fern,ochre)[number-1]
            door0, door1 = start+.46, start+1.58
            block(clay,start,door0,floor,3.10,-.025,.32)
            block(stucco,door1,start+2.08,floor,3.10,0,.32)
            block(stucco,door0,door1,2.48,3.10,0,.33)
            block(steel,door0,door1,2.415,2.485,.17,.30)
            for u in (door0+.035,door1-.035):
                block(steel,u-.035,u+.035,.175,2.445,.17,.30)
            a,b = door0+.075,door1-.075
            block(tone,a,b,.177,.97,.222,.278)
            block(metal,a+.065,b-.065,.19,.33,.213,.222)
            for u in (a+.044,b-.044):
                block(tone,u-.044,u+.044,.97,2.41,.222,.278)
            block(tone,a,b,2.26,2.415,.222,.278)
            glass(clear,a+.088,b-.088,.98,2.25,.25,1)
            block(metal,b-.17,b-.032,1.11,1.15,.146,.221)
            m.sign(f"{number:02d}",p((a+b)/2,.67,.207),.53,.32,yaw)
            win0,win1 = start+2.08,end-.23
            block(stucco,win0,win1,floor,.975,0,.26)
            block(cast,win0-.035,win1+.035,.93,1.01,-.11,.26)
            block(stucco,win0,win1,2.54,3.10,0,.28)
            block(clay,win1,end,floor,3.10,-.028,.31)
            count = max(2,round((win1-win0)/1.30))
            glass(clear,win0,win1,1.015,2.51,.145,count)
            block(steel,win0,win1,2.03,2.09,.092,.189)
            block(fir,start,end,3.095,3.23,-.063,.23)
            glass(transom,start+.14,end-.14,3.23,high-.245,.12,max(3,count))
            for u in (start+.071,end-.071):
                block(fir,u-.07,u+.07,3.18,high-.225,-.01,.24)
            block(stucco,start,end,floor,2.28,depth-.25,depth)
            block(stucco,start,end,3.09,low-.224,depth-.25,depth)
            glass(shade,start+.26,end-.26,2.30,3.07,depth-.13,max(3,count),True)
            for u in (start+.13,end-.13):
                block(stucco,u-.13,u+.13,2.27,3.10,depth-.25,depth)
            board_mid = start+width*.50
            block(fir,board_mid-1.50,board_mid+1.50,1.05,2.19,depth-.37,depth-.24)
            block(chalk,board_mid-1.45,board_mid+1.45,1.10,2.14,depth-.385,depth-.37)
            block(metal,board_mid-1.5,board_mid+1.5,1.055,1.10,depth-.48,depth-.36)
            # Tables and bent-ply chairs are visible behind the operable windows.
            for v in (2.12,4.91):
                block(maple,board_mid-1.03,board_mid+1.03,.86,.93,v-.44,v+.44)
                for du in (-.79,.79):
                    block(steel,board_mid+du-.055,board_mid+du+.055,.176,.86,v-.34,v+.34)
                for du, hand in ((-.55,-1),(.55,1)):
                    u,seat = board_mid+du,v+hand*.71
                    block(tone,u-.20,u+.20,.55,.62,seat-.19,seat+.19)
                    block(maple,u-.20,u+.20,.615,.91,seat+hand*.16-.032,seat+hand*.16+.032)
                    for dx in (-.15,.15):
                        block(steel,u+dx-.023,u+dx+.023,.177,.55,seat-.14,seat+.14)
            # Cork notice board in the reveal at child height.
            block(fir,door1+.04,start+2.035,1.05,1.80,-.055,0)
            for u,y,note in ((door1+.16,1.56,ivory),(door1+.30,1.34,ochre)):
                block(note,u-.067,u+.067,y-.10,y+.10,-.062,-.055)
            start = end

    classroom(-8.76,-9.68,True,(5.44,5.55),(1,2),7.72,4.47,3.54)
    classroom(-14.38,3.83,False,(7.36,),(3,),7.47,4.38,3.59)
    classroom(-7.02,4.77,False,(8.03,),(4,),6.55,4.66,3.61)

    # Original ceramic tile mural on the street-facing classroom end.
    box(ochre,-16.13,-9.11,.56,3.14,-9.731,-9.682)
    def mural(mat, points, offset):
        m.profile(mat,points,-9.731-offset-.008,-9.731-offset)

    mural(fern,[(-16.11,.58),(-9.13,.58),(-9.13,1.20),(-10.52,1.42),
                (-12.11,1.04),(-14.12,1.41),(-16.11,1.01)],.007)
    mural(vermilion,[(-15.14+.62*cos(tau*j/36),2.29+.62*sin(tau*j/36))
                     for j in range(36)],.009)
    mural(steel,[(-13.31,.60),(-13.08,.60),(-12.98,1.43),(-12.22,2.13),
                 (-11.91,2.33),(-12.00,2.41),(-12.92,1.82),(-12.80,2.35),
                 (-12.84,2.83),(-12.96,2.82),(-12.98,2.31),(-13.19,1.72),
                 (-13.65,2.04),(-14.12,2.45),(-14.23,2.37),(-13.82,1.90),(-13.30,1.45)],.022)
    for mat,base,tip,bulge in (
            (blue,(-14.04,2.33),(-15.04,2.72),.22),
            (ivory,(-13.69,2.00),(-14.58,1.82),.19),
            (fern,(-12.92,2.39),(-13.28,3.05),.17),
            (blue,(-12.83,2.62),(-12.30,3.06),.20),
            (ivory,(-12.30,2.13),(-11.39,2.09),.20),
            (fern,(-12.02,2.31),(-11.26,2.82),.23)):
        ax,ay = base
        bx,by = tip
        length = dist(base,tip)
        dx,dy = (by-ay)*bulge/length,(ax-bx)*bulge/length
        mural(mat,[base,(ax*.55+bx*.45+dx,ay*.55+by*.45+dy),tip,
                   (ax*.42+bx*.58-dx,ay*.42+by*.58-dy)],.034)
    for k in range(1,11):
        x = -16.13+k*.638
        box(joint,x-.006,x+.006,.57,3.13,-9.779,-9.773)
    for y in (1.20,1.84,2.48):
        box(joint,-16.12,-9.12,y-.006,y+.006,-9.782,-9.778)

    # Three connected galleries shelter the walk from the bell to every teaching wing.
    def flat_canopy(x0,x1,z0,z1,top):
        roof_slab([(x0,top,z0),(x1,top,z0),(x1,top,z1),(x0,top,z1)],.17)

    def post(x,z,top):
        m.box(steel,(x,(top+floor)/2,z),(.125,top-floor,.125))
        m.box(cast,(x,.275,z),(.235,.23,.235))

    flat_canopy(-8.84,-5.99,-10.71,1.52,3.13)
    flat_canopy(-6.01,2.10,-10.72,-7.42,3.125)
    box(steel,-8.80,2.10,2.72,3.105,-10.753,-10.60)
    m.sign("ÁRBOL ELEMENTARY",(-4.39,2.91,-10.766),5.58,.29)
    for z in (-10.45,-6.90,-4.24,-.60):
        post(-6.15,z,2.96)
    box(fir,-6.24,-6.06,2.78,2.96,-10.60,1.53)
    flat_canopy(-14.29,1.11,1.51,3.90,3.17)
    flat_canopy(-7.01,1.09,3.89,4.80,3.18)
    flat_canopy(1.10,6.42,1.68,3.76,3.20)
    for x in (-13.97,-10.15,-6.14,-2.70,1.05,5.97):
        post(x,1.70,2.999)
    box(fir,-14.20,1.12,2.80,3.00,1.58,1.77)
    for x,z,w,d in ((-7.43,-5.59,.18,1.15),(-4.79,2.60,1.30,.16),(-4.50,-9.22,1.30,.16)):
        m.box(lamp,(x,2.934,z),(w,.045,d))

    # Two raked blades carry the high butterfly canopy. A separate sprung yoke
    # suspends the bronze bell above the uninterrupted entrance passage.
    m.profile(clay,[(-2.87,floor),(-2.16,floor),(-2.26,4.04),(-2.02,8.09),
                    (-2.72,8.38),(-3.04,4.56)],-10.11,-9.11)
    m.profile(cast,[(1.31,floor),(1.77,floor),(1.91,4.07),(2.31,7.93),
                    (1.71,7.84),(1.38,4.35)],-9.97,-9.26)
    stations = [(-3.73,8.90,-10.87,-8.54),(-.48,7.84,-10.65,-8.76),
                (3.07,8.20,-10.31,-8.98)]
    for i,(a,b) in enumerate(zip(stations,stations[1:])):
        ring = [(a[0],a[1],a[2]),(b[0],b[1],b[2]),
                (b[0],b[1]-.10,b[3]),(a[0],a[1]-.10,a[3])]
        roof_slab(ring,.246,vermilion,fir,vermilion,(0,1,2) if i else (0,2,3))
    box(steel,-2.47,1.91,7.35,7.58,-9.82,-9.51)
    box(fir,-1.29,.40,7.19,7.38,-9.88,-9.44)
    for x in (-1.10,.19):
        box(patina,x-.057,x+.057,7.15,7.41,-9.91,-9.42)
    bx,bz,lip = -.45,-9.66,5.94
    bell_profile = [(.15,1.23),(.27,1.13),(.36,.95),(.39,.66),(.45,.44),
                    (.58,.23),(.74,.11),(.77,.03),(.75,0),(.66,0),(.60,.105),
                    (.47,.27),(.38,.47),(.31,.72),(.27,.96),(.15,1.05)]
    for j,((ra,ya),(rb,yb)) in enumerate(zip(bell_profile,bell_profile[1:])):
        for k in range(32):
            a,b = tau*k/32,tau*(k+1)/32
            m.quad(bronze if j<9 else patina,
                   (bx+rb*cos(a),lip+yb,bz+rb*sin(a)),(bx+ra*cos(a),lip+ya,bz+ra*sin(a)),
                   (bx+ra*cos(b),lip+ya,bz+ra*sin(b)),(bx+rb*cos(b),lip+yb,bz+rb*sin(b)))
    m.cyl(patina,(bx,7.13,bz),.105,.18,16)
    m.cyl(patina,(bx,6.44,bz),.039,1.18,12)
    m.cyl(bronze,(bx,5.87,bz),.116,.13,20,top_radius=.089)
    m.cyl(patina,(bx,5.77,bz),.055,.10,16,top_radius=.097)

    # Open-air science classroom below a chamfered shed, with a working
    # demonstration bench at its open edge and a continuous passage behind the board.
    outline = [(-.49,-2.51),(3.39,-3.31),(5.77,-2.07),(5.77,1.73),(-.49,1.73)]
    def porch_y(x):
        return 3.18+.087*(x+.49)
    roof_slab([(x,porch_y(x),z) for x,z in outline],.19,ochre,fir,ochre)
    for x,z in ((-.32,-2.32),(5.51,-1.86),(-.32,1.48),(5.51,1.48)):
        top = porch_y(x)-.19
        m.box(fir,(x,(top+floor)/2,z),(.15,top-floor,.15))
        m.box(steel,(x,.28,z),(.19,.24,.19))
        direction = 1 if x<0 else -1
        m.beam(fir,(x,top-.62,z),(x+direction*.75,porch_y(x+direction*.75)-.25,z),.13,.17)
    for x in (.44,1.55,2.67,3.80,4.93):
        front = (-2.51-.80*(x+.49)/3.88 if x<3.39 else -3.31+1.24*(x-3.39)/2.38)
        m.beam(fir,(x,porch_y(x)-.26,front+.10),(x,porch_y(x)-.26,1.59),.095,.13)
    box(fir,.42,3.83,.96,2.53,1.19,1.32)
    box(chalk,.48,3.77,1.02,2.47,1.169,1.19)
    box(metal,.39,3.86,.94,1.00,1.04,1.33)
    for x in (.58,3.66):
        box(steel,x-.047,x+.047,floor,2.48,1.32,1.41)
    # A chalk diagram of leaf venation, drawn on the outdoor teaching board.
    leaf = [(1.05,1.37),(1.25,1.82),(1.71,2.09),(2.42,2.20),
            (2.14,1.70),(1.68,1.43),(1.05,1.37)]
    for a,b in zip(leaf,leaf[1:]):
        m.beam(ivory,(a[0],a[1],1.158),(b[0],b[1],1.158),.020)
    for a,b in (((1.02,1.33),(2.41,2.18)),((1.59,1.68),(1.60,2.00)),
                ((1.85,1.84),(2.09,1.74))):
        m.beam(ivory,(a[0],a[1],1.156),(b[0],b[1],1.156),.018)
    for x in (1.15,3.69):
        box(maple,x-.74,x+.74,.84,.93,-1.39,-.63)
        for dx in (-.52,.52):
            box(steel,x+dx-.043,x+dx+.043,floor,.84,-1.31,-.71)
        for z in (-1.78,-.26):
            box(blue,x-.59,x+.59,.54,.61,z-.15,z+.15)
            for dx in (-.39,.39):
                box(steel,x+dx-.043,x+dx+.043,floor,.54,z-.115,z+.115)
    for x in (1.01,1.31,3.77):
        m.cyl(clay,(x,1.035,-1.04),.064,.20,12,top_radius=.097)
        m.cyl(chalk,(x,1.135,-1.04),.079,.012,12)

    # Community hall. Bent timber portals carry a shallow barrel with a clipped
    # corner, exposing the glass return and the short thrust stage to the courtyard.
    west,east,front,rear = 6.10,16.58,-2.61,11.16
    rx0,rx1 = west-.59,east+.60
    def hall_y(x,z):
        t = (x-rx0)/(rx1-rx0)
        return 4.17+.34*t+1.69*sin(pi*t)+.043*(rear-z)

    def hall_front(x):
        return front-.66+max(0,x-14.79)*.86

    xs = [rx0+(rx1-rx0)*i/12 for i in range(13)]
    for i,(a,b) in enumerate(zip(xs,xs[1:])):
        ring = [(x,hall_y(x,z),z) for x,z in ((a,hall_front(a)),(b,hall_front(b)),
                                               (b,rear+.54),(a,rear+.54))]
        outside = [0,2]
        if i==0:
            outside.append(3)
        if i==len(xs)-2:
            outside.append(1)
        roof_slab(ring,.225,roof,maple,hem,outside)
        if i:
            za,zb = hall_front(a)+.045,rear+.49
            m.beam(hem,(a,hall_y(a,za)+.021,za),(a,hall_y(a,zb)+.021,zb),.050,.042)
    plan = [(west,front),(14.64,front),(east,-.94),(east,rear),(west,rear)]
    m.prism(maple,plan,floor+.002,floor+.022)
    for z in (-1.49,2.42,6.43,10.48):
        beam_end = min(rx1,14.79+(z-front+.66)/.86)
        support = east-.20 if z>=-.94 else 14.64+(z-front)*(east-14.64)/(-.94-front)-.13
        cuts = [x for x in xs if x<beam_end]+[beam_end]
        for a,b in zip(cuts,cuts[1:]):
            m.beam(fir,(a,hall_y(a,z)-.35,z),(b,hall_y(b,z)-.35,z),.17,.25)
        for x in (west+.19,support):
            hi = hall_y(x,z)-.41
            box(fir,x-.115,x+.115,floor+.02,hi,z-.12,z+.12)
            box(steel,x-.138,x+.138,floor+.02,.47,z-.142,z+.142)

    def curtain_wall(points, door_span=None, sill=.49):
        for j,(a,b) in enumerate(zip(points,points[1:])):
            ax,az = a
            bx,bz = b
            base = floor+.045 if j==door_span else sill
            ha,hb = hall_y(ax,az)-.235,hall_y(bx,bz)-.235
            if base>.30:
                m.beam(cast,(ax,(base+floor)/2,az),(bx,(base+floor)/2,bz),.23,base-floor)
            m.quad(clear,(ax,base,az),(ax,2.64,az),(bx,2.64,bz),(bx,base,bz))
            m.quad(transom,(ax,2.64,az),(ax,ha,az),(bx,hb,bz),(bx,2.64,bz))
            for y in (base,2.64):
                m.beam(steel,(ax,y,az),(bx,y,bz),.105,.080)
            m.beam(steel,(ax,ha,az),(bx,hb,bz),.115,.13)
            if j==door_span:
                mid = ((ax+bx)/2,(az+bz)/2)
                length = dist(a,b)
                ux,uz = (bx-ax)/length,(bz-az)/length
                m.box(steel,(mid[0],(base+2.64)/2,mid[1]),(.078,2.64-base,.090))
                for u in (-.14,.14):
                    handle = (mid[0]+u*ux+.075*uz,1.33,mid[1]+u*uz-.075*ux)
                    m.box(metal,handle,(.035,.48,.068),0 if ux else -90)
        for x,z in points:
            top = hall_y(x,z)-.22
            box(steel,x-.045,x+.045,floor+.023,top,z-.05,z+.05)

    curtain_wall([(west,front),(8.15,front),(10.30,front),(12.48,front),
                  (14.64,front),(15.62,-1.77),(east,-.94)],door_span=1)
    box(steel,8.13,10.32,2.65,3.01,front-.083,front+.01)
    m.sign("ASSEMBLY",(9.225,2.83,front-.094),1.84,.23)
    curtain_wall([(east,z) for z in (-.94,1.26,3.50,5.74,7.91)],sill=.68)
    curtain_wall([(west,z) for z in (rear,9.21,6.95,4.99,3.71,1.68,.05,front)],
                 door_span=4,sill=.49)
    for z0,z1 in ((7.91,8.25),(9.47,rear)):
        box(stucco,east-.24,east,floor,3.15,z0,z1)
    box(stucco,east-.24,east,2.45,3.15,8.25,9.47)
    box(steel,east-.15,east-.085,floor+.022,2.44,8.26,9.46)
    box(metal,east-.085,east-.016,1.18,1.23,9.14,9.36)
    for i in range(6):
        box(hem,east-.087,east-.053,.38+i*.065,.41+i*.065,8.43,9.28)
    side_hi = min(hall_y(east,rear),hall_y(east,7.91))-.22
    m.quad(shade,(east-.09,3.15,7.91),(east-.09,hall_y(east,7.91)-.23,7.91),
           (east-.09,side_hi,rear),(east-.09,3.15,rear))
    for z in (7.94,9.48,rear-.05):
        box(steel,east-.135,east-.045,3.14,hall_y(east,z)-.22,z-.045,z+.045)
    # Sun fins protect the afternoon elevation and throw broad shadows across the glass.
    for z in (1.26,3.50,5.74,7.91):
        box(fir,east-.04,east+.48,.67,3.38,z-.058,z+.058)
    for y in (2.87,3.17):
        box(hem,east+.04,east+.54,y,y+.075,1.19,7.98)
    rear_x = [west+(east-west)*i/10 for i in range(11)]
    for i,(a,b) in enumerate(zip(rear_x,rear_x[1:])):
        ring = [(x,hall_y(x,z)-.223,z) for x,z in
                ((a,rear-.25),(b,rear-.25),(b,rear),(a,rear))]
        window = i in (2,3,4,6,7)
        base = 4.52 if window else floor
        ends = (0,2,3) if i==0 else (0,1,2) if i==len(rear_x)-2 else (0,2)
        shell(ring,[(x,base,z) for x,y,z in ring],stucco,stucco,stucco,ends)
        if window:
            box(stucco,a,b,floor,3.79,rear-.25,rear)
            m.quad(shade,(b,3.79,rear-.11),(b,4.52,rear-.11),
                   (a,4.52,rear-.11),(a,3.79,rear-.11))
            for x in (a+.030,b-.030):
                box(steel,x-.030,x+.030,3.79,4.52,rear-.17,rear-.07)
            if i in (2,6):
                box(stucco,a,a+.065,3.79,4.52,rear-.25,rear)
            if i in (4,7):
                box(stucco,b-.065,b,3.79,4.52,rear-.25,rear)
            box(hem,a,b,3.76,3.81,rear-.15,rear+.095)
    # Stage apron, side steps, acoustic back and the gathered house curtains.
    box(fir,7.03,15.77,floor+.023,.53,8.72,10.90)
    box(maple,7.00,15.80,.53,.61,8.66,10.92)
    for i in range(3):
        step = 7.71+.318*i
        box(maple,13.93,15.35,floor+.023,floor+.023+(i+1)*.142,step,step+.318)
    box(steel,7.02,15.71,.61,3.64,10.69,10.83)
    for i in range(22):
        x = 7.36+i*.38
        box(fir,x-.102,x+.102,.61,3.57,10.64,10.71)
    for sx in (7.41,14.55):
        for i in range(5):
            x = sx+.17*i
            box(vermilion,x-.095,x+.095,.63,3.83,10.02+(i%2)*.08,10.23)
    box(steel,7.17,15.50,3.79,3.91,10.02,10.27)
    for x in (8.18,11.33,14.47):
        for z in (2.37,6.42):
            hi = hall_y(x,z)-.40
            m.cyl(steel,(x,(hi+3.32)/2,z),.019,hi-3.32,8)
            m.cyl(ochre,(x,3.23,z),.24,.19,20,top_radius=.09)
            m.cyl(lamp,(x,3.125,z),.228,.028,20)
    # Two mobile, folding lunch tables flank the glazed approach to the stage.
    for x,z in ((8.55,1.27),(13.99,4.96)):
        box(maple,x-.56,x+.56,.88,.95,z-1.30,z+1.30)
        for dx in (-.80,.80):
            box(blue,x+dx-.15,x+dx+.15,.54,.61,z-1.19,z+1.19)
        for dz in (-.87,.87):
            box(steel,x-.84,x+.84,.42,.49,z+dz-.047,z+dz+.047)
            for dx in (-.44,.44):
                box(steel,x+dx-.040,x+dx+.040,.185,.88,z+dz-.053,z+dz+.053)
            for dx in (-.80,.80):
                box(steel,x+dx-.037,x+dx+.037,.48,.56,z+dz-.043,z+dz+.043)

    # A seat circles the school bay laurel. Its crown consists of open sprays
    # of folded leaves, so the gallery and classroom numbers can be seen through it.
    bark = m.mat("Grey laurel bark","#86775c",.91)
    soil = m.mat("Dark garden soil","#66533c",.94)
    leaves = [m.mat("Laurel leaf "+str(i),c,.79) for i,c in enumerate(
              ("#556e4c","#688157","#768d5f","#8e9c70"))]
    cx,cz = -3.18,-3.90
    m.cyl(cast,(cx,.332,cz),1.18,.344,36)
    m.cyl(soil,(cx,.509,cz),1.06,.014,36)
    for i in range(12):
        a,b = tau*i/12+.014,tau*(i+1)/12-.014
        arc = [a+(b-a)*j/4 for j in range(5)]
        ring = [(cx+1.39*cos(t),cz+1.39*sin(t)) for t in arc]
        ring += [(cx+1.069*cos(t),cz+1.069*sin(t)) for t in reversed(arc)]
        m.prism(maple,ring,.475,.577)

    def limb(a,b,r0,r1,n=7):
        length = dist(a,b)
        vx,vy,vz = ((b[i]-a[i])/length for i in range(3))
        xz = (vx*vx+vz*vz)**.5
        ux,uz = (vz/xz,-vx/xz) if xz>1e-8 else (1,0)
        wx,wy,wz = -vy*uz,vx*uz-vz*ux,vy*ux
        def point(c,r,t):
            cs,sn = r*cos(t),r*sin(t)
            return (c[0]+ux*cs+wx*sn,c[1]+wy*sn,c[2]+uz*cs+wz*sn)
        for j in range(n):
            t,u = tau*j/n,tau*(j+1)/n
            m.quad(bark,point(a,r0,t),point(b,r1,t),point(b,r1,u),point(a,r0,u))

    def leaf(mat,base,t,length,width,rise):
        x,y,z = base
        dx,dz = cos(t),sin(t)
        tip = (x+dx*length,y+rise,z+dz*length)
        mid = (x+dx*length*.46,y+rise*.46-width*.39,z+dz*length*.46)
        a = (mid[0]-dz*width,mid[1],mid[2]+dx*width)
        b = (mid[0]+dz*width,mid[1],mid[2]-dx*width)
        for triangle in ((base,a,tip),(base,tip,b)):
            m.tri(mat,*triangle)
            m.tri(mat,*reversed(triangle))

    rng = Random(1974)
    root = (cx,.48,cz)
    fork = (cx+.13,1.53,cz-.04)
    limb(root,fork,.144,.114,10)
    for i in range(8):
        t = tau*i/8+rng.uniform(-.17,.17)
        run = rng.uniform(.72,1.27)
        elbow = (fork[0]+.43*cos(t),1.99+rng.uniform(0,.35),fork[2]+.43*sin(t))
        end = (cx+run*cos(t),2.83+rng.uniform(.10,.74),cz+run*sin(t))
        limb(fork,elbow,.089,.061)
        limb(elbow,end,.061,.031)
        for k in range(4):
            f = .40+.17*k
            start = tuple(elbow[j]+(end[j]-elbow[j])*f for j in range(3))
            az = t+(k-1.5)*.47+rng.uniform(-.18,.18)
            reach = rng.uniform(.50,.91)
            tip = (start[0]+reach*cos(az),start[1]+rng.uniform(.34,.76),start[2]+reach*sin(az))
            limb(start,tip,.035,.014,6)
            for n in range(3):
                f = .26+.32*n
                p = tuple(start[j]+(tip[j]-start[j])*f for j in range(3))
                v = az+(-1 if n%2 else 1)*rng.uniform(.45,1.14)
                run = rng.uniform(.38,.64)
                rise = rng.uniform(-.07,.27)
                endlet = (p[0]+run*cos(v),p[1]+rise,p[2]+run*sin(v))
                limb(p,endlet,.019,.006,3)
                for k2 in range(5):
                    f = .12+.20*k2
                    bud = tuple(p[j]+(endlet[j]-p[j])*f for j in range(3))
                    for hand in (-1,1):
                        leaf(leaves[rng.randrange(4)],bud,v+hand*rng.uniform(.65,1.08),
                             rng.uniform(.17,.27),rng.uniform(.041,.060),rng.uniform(-.09,.12))
