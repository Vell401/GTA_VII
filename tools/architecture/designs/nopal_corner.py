"""Nopal, a five-storey Streamline apartment house on a rounded street corner."""
from math import cos, pi, sin


TITLE = "Угловой дом Nopal"
CATEGORY = "Жильё"


def build(m):
    stucco = m.mat("Nopal sunburnt salmon", "#dc927b", .88, finish="plaster")
    blush = m.mat("Faded limewash", "#e7aa8d", .92, finish="plaster")
    clay = m.mat("Red oxide base coat", "#b36958", .91, finish="plaster")
    stone = m.mat("Buff cast trim", "#e9cda6", .84, finish="concrete")
    base = m.mat("Weathered render", "#a58b73", .92, finish="concrete")
    tar = m.mat("Patched felt", "#696560", .96, finish="concrete")
    ivory = m.mat("Almond sash enamel", "#dfcdb0", .59)
    pine = m.mat("Old spruce paint", "#344f4b", .55, .15)
    tile = m.mat("Bottle green glaze", "#377560", .28, .13)
    jade = m.mat("Replacement tile", "#59957c", .32, .09)
    iron = m.mat("Blackened angle iron", "#393e41", .58, .48)
    tin = m.mat("Dull galvanized tin", "#899089", .46, .42)
    brass = m.mat("Worn brass", "#c79a5e", .46, .60)
    fir = m.mat("Shellacked Douglas fir", "#885039", .61, finish="wood")
    room = m.mat("Shaded room", "#344955", .68)
    sky = m.mat("Bay reflection", "#648593", .24, .32)
    glass = m.mat("Clear rolled glass", "#afcfdd", .17, .15, alpha=.22)
    block = m.mat("Pressed glass", "#96b0aa", .33, .22)
    cotton = m.mat("Unbleached cotton", "#d0bfa1", .91, double_sided=True)
    canvas = m.mat("Washed teal canvas", "#57847b", .90, double_sided=True)
    leaf = m.mat("Succulent leaves", "#72834d", .87, double_sided=True)
    honey = m.mat("Lamplit shade", "#edb376", .72, emission=.32)
    opal = m.mat("Opal porch glass", "#ffe4b2", .34, emission=.76)

    left, right, front, rear = -8.95, 8.95, -7.05, 7.20
    radius = 3.95
    cx, cz = right-radius, front+radius
    stations = [cx+radius*pi*j/36 for j in range(19)]
    end = stations[-1]
    levels = (0, 3.45, 6.43, 9.41, 12.39, 15.37)
    roof = levels[-1]

    # Street stations run along +X, around the quarter circle and then along
    # +Z. Concentric offsets keep the stone bands, glazing and reveals joined.
    def street(u, y, d):
        if u <= cx:
            return u, y, front-d
        if u >= end:
            return right+d, y, cz+u-end
        angle = (u-cx)/radius
        return cx+(radius+d)*sin(angle), y, cz-(radius+d)*cos(angle)

    def back(u, y, d):
        return -u, y, rear+d

    def alley(u, y, d):
        return left-d, y, -u

    def angle(f, u):
        if f == street:
            return min(pi/2, max(0, (u-cx)/radius))
        return pi if f == back else -pi/2

    def box(mat, f, u, y, d, w, h, depth):
        m.box(mat, f(u, y, d), (w, h, depth), -angle(f, u)*180/pi)

    def spans(f, a, b):
        split = [a]
        if f == street:
            split.extend(u for u in stations if a+.0001 < u < b-.0001)
        split.append(b)
        return zip(split, split[1:])

    def panel(mat, f, a, b, low, high, d):
        for l, r in spans(f, a, b):
            points = [f(l, low, d), f(l, high, d), f(r, high, d), f(r, low, d)]
            if f == street and l >= cx and r <= end:
                # Smooth plaster around the bend without stretching its grain.
                normals = [(sin(angle(f, u)), 0, -cos(angle(f, u))) for u in (l,l,r,r)]
                uv = [(u/2, -v/2) for u, v in ((l,low),(l,high),(r,high),(r,low))]
                m._face(mat, points, uv, normals)
            else:
                m.quad(mat, *points)

    def edge(mat, f, a, b, low, high, d0, d1, sides):
        if "l" in sides:
            m.quad(mat, f(a,low,d0), f(a,high,d0), f(a,high,d1), f(a,low,d1))
        if "r" in sides:
            m.quad(mat, f(b,high,d0), f(b,low,d0), f(b,low,d1), f(b,high,d1))
        for l, r in spans(f, a, b):
            if "t" in sides:
                m.quad(mat, f(l,high,d0), f(r,high,d0), f(r,high,d1), f(l,high,d1))
            if "b" in sides:
                m.quad(mat, f(r,low,d0), f(l,low,d0), f(l,low,d1), f(r,low,d1))

    def trim(mat, f, a, b, low, high, d0, d1, sides="lrtb"):
        panel(mat,f,a,b,low,high,d1)
        edge(mat,f,a,b,low,high,d0,d1,sides)

    def plan(reach):
        return ([(left-reach,front-reach)] +
                [street(u,0,reach)[::2] for u in stations] +
                [(right+reach,rear+reach),(left-reach,rear+reach)])

    # Casements follow the bow in three separate groups. A reveal continues
    # behind each frame to the room, with the blind set back from the glass.
    def window(f, a, b, sill, head, seed, bow):
        count = (4 if b-a > 3 else 3) if bow else (2 if b-a > 1.52 else 1)
        t = -.17-.041*(seed % 3)
        bars = [a+(b-a)*i/count for i in range(count+1)]
        if bow and a < cx:
            bars = [a, (a+cx)/2, cx, stations[2], b]
        if bow and b > end:
            bars = [a, stations[16], end, (end+b)/2, b]
        edge(clay,f,a,b,sill,head,0,t-.16,"lrt")
        lit = seed % 13 in (1, 8)
        panel(honey if lit else room,f,a,b,sill,head,t-.16)
        mid = head-.49 if f == street else (sill+head)*.50
        if not lit:
            panel(sky,f,a,b,mid,head,t-.14)
        cloth = cotton if seed % 5 else canvas
        pick = seed % 7
        if pick in (0, 3, 5):
            drop = (head-sill)*(.30+.09*pick)
            panel(cloth,f,a,b,head-drop,head,t-.084)
            panel(ivory,f,a,b,head-drop,head-drop+.034,t-.074)
        elif pick in (1, 2, 6):
            # Drapes pulled to the two ends of the casement.
            for u, sign in ((a,1),(b,-1)):
                for j in range(3):
                    s = u+sign*j*.094
                    p = t-.063-.019*(j%2)
                    q = t-.063-.019*((j+1)%2)
                    m.quad(cloth,f(s,sill,p),f(s,head,p),
                           f(s+sign*.094,head,q),f(s+sign*.094,sill,q))
        panel(glass,f,a,b,sill,head,t)
        paint = pine if seed % 6 == 2 or f != street else ivory
        for u in bars:
            u = max(a+.037,min(u,b-.037))
            box(paint,f,u,(sill+head)/2,t+.038,.074,head-sill,.095)
        for y in (sill+.034, mid, head-.034):
            trim(paint,f,a,b,y-.034,y+.034,t-.008,t+.072,"tb")
        if bow:
            edge(stone,f,a,b,sill,head,0,t-.16,"b")
        else:
            trim(stone if f == street else base,f,a-.11,b+.11,sill-.109,sill,t-.16,.157)

    def stair_light(a, b, sill, head, row):
        edge(clay,street,a,b,sill,head,0,-.17,"lrtb")
        panel(pine,street,a,b,sill,head,-.17)
        for i in range(5):
            x = a+i*.24
            for j in range(9):
                y = sill+j*.24
                color = honey if row == 2 else sky if (i+j*3) % 8 == 3 else block
                panel(color,street,x+.011,x+.229,y+.011,y+.229,-.133)
                panel(ivory,street,x+.028,x+.078,y+.184,y+.201,-.129)
        trim(stone,street,a-.065,b+.065,sill-.084,sill,-.17,.071)

    def wall(f, a, b, row, holes, seed):
        low, high = levels[row:row+2]
        last = a
        for i, (l,r,sill,head,kind) in enumerate(holes):
            panel(stucco,f,last,l,low,high,0)
            panel(stucco,f,l,r,head,high,0)
            if sill > low:
                panel(stucco,f,l,r,low,sill,0)
            if kind == "stair":
                stair_light(l,r,sill,head,row)
            elif kind in ("flat","bow"):
                window(f,l,r,sill,head,seed+10*row+11*i,kind == "bow")
            last = r
        panel(stucco,f,last,b,low,high,0)

    for row, y in enumerate(levels[:-1]):
        sill, head = (y+.82,y+2.49) if row else (1.09,2.77)
        entry = (-.60,.60,y+.37,y+2.53,"stair") if row else (-1.08,1.08,0,2.69,"door")
        wall(street,left,end+rear-cz,row,[
            (-8.20,-5.88,sill,head,"flat"),(-4.84,-2.62,sill,head,"flat"),entry,
            (2.57,stations[4],sill,head,"bow"),(stations[5],stations[13],sill,head,"bow"),
            (stations[14],end+2.43,sill,head,"bow"),
            (end+3.47,end+5.25,sill,head,"flat"),(end+5.96,end+7.13,sill+.28,head,"flat"),
            (end+7.86,end+9.60,sill,head,"flat")],3)
        yard = (-.67,.67,y+.64,head,"flat") if row else (-.67,.67,0,2.32,"door")
        wall(back,-right,-left,row,[
            (-8.02,-6.14,sill,head,"flat"),(-5.36,-4.29,sill+.33,head,"flat"),
            (-3.38,-1.74,sill,head,"flat"),yard,(1.89,3.54,sill,head,"flat"),
            (4.38,5.53,sill+.33,head,"flat"),(6.36,8.05,sill,head,"flat")],5)
        wall(alley,-rear,-front,row,[
            (-6.25,-4.54,sill,head,"flat"),(-3.77,-2.60,sill+.25,head,"flat"),
            (-.66,.66,sill,head,"flat"),(2.42,3.61,sill+.25,head,"flat"),
            (4.41,6.18,sill,head,"flat")],9)
        # Cantilevered brows wrap each living room and end shy of the stair.
        trim(stone,street,2.28,end+2.72,sill-.131,sill,0,.235)
        trim(blush,street,2.20,end+2.80,head,head+.166,0,.334)
        trim(stone,street,2.11,end+2.89,head+.166,head+.229,0,.375)
        trim(clay,street,2.40,end+2.60,head+.304,head+.376,0,.061)
        for a,b in ((-8.42,-5.66),(-5.06,-2.40)):
            trim(blush,street,a,b,head,head+.152,0,.215)

    m.prism(base,plan(0),0,.035)
    for f, intervals in ((street,[(left,-1.08),(1.08,end+rear-cz)]),
                         (back,[(-right,-.67),(.67,-left)]),(alley,[(-rear,-front)])):
        for a,b in intervals:
            trim(base,f,a,b,.023,.47,0,.085)
            trim(clay,f,a,b,.47,.71,0,.051)
            trim(stone,f,a,b,.71,.777,0,.117)

    # A shallow terrazzo ramp and an uninterrupted landing lead into the
    # tiled recess. All mailboxes and the call panel are off the walking line.
    m.prism(stone,[(-1.08,front-.32),(1.08,front-.32),(1.08,front+1.15),(-1.08,front+1.15)],0,.065)
    m.quad(stone,(-1.08,.065,front-.32),(1.08,.065,front-.32),
           (1.08,0,front-.48),(-1.08,0,front-.48))
    for sign in (-1,1):
        x = sign*1.08
        cap = [(x,0,front-.32),(x,.065,front-.32),(x,0,front-.48)]
        m.tri(stone,*(cap if sign < 0 else reversed(cap)))
        box(pine,street,sign*1.35,1.35,-.52,.54,2.70,1.20)
        box(base,street,sign*1.35,.124,.058,.568,.248,.199)
        for i in range(3):
            u = sign*(1.17+i*.18)
            for j in range(13):
                y = .255+j*.188
                color = jade if (3*i+5*j+sign) % 17 in (1,4,8) else tile
                panel(color,street,u-.085,u+.085,y,y+.178,.094)
        # Grouted ceramic returns, with alternate batches of green glaze.
        for i in range(6):
            z = front-.075+.20*i
            for j in range(13):
                y = .255+j*.188
                color = jade if (i+j*3+sign) % 13 == 4 else tile
                quad = [(x-sign*.01,y,z),(x-sign*.01,y+.178,z),
                        (x-sign*.01,y+.178,z+.19),(x-sign*.01,y,z+.19)]
                m.quad(color,*(quad if sign < 0 else reversed(quad)))
        box(tile,street,sign*1.62,1.478,.10,.079,2.46,.13)
        box(tile,street,sign*1.076,1.478,.08,.056,2.46,.068)
    box(iron,street,0,1.38,-1.16,2.16,2.64,.12)
    box(fir,street,0,1.146,-1.074,1.13,2.162,.094)
    for a,b in ((-.996,-.638),(-.443,.443),(.638,.996)):
        trim(pine,street,a,b,.70,2.127,-1.105,-1.012)
        panel(sky,street,a+.025,b-.025,.734,2.092,-1.006)
        panel(glass,street,a,b,.722,2.116,-.979)
        for y in (1.674,1.789):
            box(fir,street,(a+b)/2,y,-.97,b-a,.036,.078)
        if a < -.6 or b > .6:
            box(pine,street,(a+b)/2,.366,-1.053,b-a,.603,.148)
    for sign in (-1,1):
        box(fir,street,.586*sign,1.15,-1.039,.102,2.20,.142)
        box(fir,street,.212*sign,1.42,-.953,.034,1.37,.078)
        box(fir,street,.236*sign,.44,-1.003,.39,.295,.052)
    box(brass,street,0,.184,-1.016,1.015,.168,.034)
    box(brass,street,.493,1.13,-1.009,.095,.46,.066)
    for y in (.976,1.287):
        box(brass,street,.493,y,-.946,.042,.042,.145)
    box(brass,street,.493,1.132,-.875,.043,.346,.044)
    trim(fir,street,-1.07,1.07,2.22,2.671,-1.108,-.979)
    panel(pine,street,-1.01,1.01,2.275,2.61,-.965)
    m.sign("N O P A L",street(0,2.444,-.953),1.16,.205,color="#f7dfb0")
    box(iron,street,-1.352,1.401,.119,.327,.612,.092)
    box(brass,street,-1.352,1.401,.166,.29,.577,.025)
    for j in range(5):
        for sign in (-1,1):
            x, y = -1.353+sign*.068, 1.182+j*.079
            panel(ivory,street,x-.058,x+.017,y-.022,y+.023,.182)
            box(iron,street,x+.046,y,.186,.035,.036,.03)
    for j in range(3):
        panel(iron,street,-1.435,-1.269,1.586+.029*j,1.598+.029*j,.182)
    box(pine,street,1.35,1.88,.124,.411,.27,.078)
    m.sign("624",street(1.35,1.881,.169),.338,.175,color="#f2d89e")
    m.box(iron,(1.026,1.375,front+.531),(.112,.803,.886))
    for i in range(2):
        for j in range(5):
            y,z = 1.069+j*.153,front+.327+i*.411
            m.box(tin,(.96,y,z),(.031,.138,.395))
            m.box(iron,(.939,y+.021,z),(.017,.036,.317))
            m.box(ivory,(.937,y-.027,z-.098),(.013,.036,.137))

    # Cast hood with swept corners and a folded flashing over the tie rods.
    def hood(extra):
        curve = [(1.224+(.47+extra)*cos(i*pi/16),front-.56-(.47+extra)*sin(i*pi/16))
                 for i in range(9)]
        return [(-1.694-extra,front+1.116),(1.694+extra,front+1.116)] + curve + [
            (-x,z) for x,z in reversed(curve)]
    m.prism(stone,hood(0),2.69,2.846)
    m.prism(pine,hood(.025),2.846,2.928)
    m.prism(tin,hood(.044),2.928,2.963)
    for sign in (-1,1):
        x = sign*1.309
        m.beam(iron,street(x,2.951,.86),street(x,3.519,.119),.035)
        box(iron,street,x,3.529,.103,.119,.152,.222)
        m.cyl(iron,street(.754*sign,2.651,.10),.121,.079,12)
        m.cyl(opal,street(.754*sign,2.565,.10),.083,.113,12,.111)

    # Fluted fins frame the stair. A small fired-clay prickly pear marks its
    # stepped head without a roof sign or a separate shop fascia.
    for sign in (-1,1):
        for x,w,reach,top,mat in ((.853,.28,.308,roof+1.82,stone),
                                  (1.107,.23,.213,roof+1.55,blush),
                                  (1.305,.164,.129,roof+1.31,clay)):
            box(mat,street,sign*x,(top+2.96)/2,(reach-.22)/2,w,top-2.96,reach+.22)
    box(stucco,street,0,roof+.781,-.084,1.454,2.14,.36)
    box(stone,street,0,roof+1.919,-.02,1.99,.148,.711)
    m.profile(stone,[(-.69,roof+.36),(-.69,roof+1.42),(-.469,roof+1.42),(-.469,roof+1.642),
                     (.469,roof+1.642),(.469,roof+1.42),(.69,roof+1.42),(.69,roof+.36)],
              front-.153,front-.069)
    for i,(x,h,w,r,tilt,mat) in enumerate(((0,.693,.20,.30,0,pine),(-.262,.963,.135,.262,-.59,tile),
                                          (.262,.983,.157,.266,.67,pine),(.015,1.184,.142,.246,.15,tile),
                                          (.393,1.229,.063,.071,0,clay),(-.376,1.211,.068,.071,0,clay))):
        shape = [(x+w*cos(j*pi/7)+tilt*r*sin(j*pi/7),roof+h+r*sin(j*pi/7)) for j in range(14)]
        m.profile(mat,shape,front-.19-.009*i,front-.14)

    # Low parapet at the back, two steps up to the curved crown on the street.
    deck = roof+.064
    m.prism(tar,plan(0),roof,deck)
    for f, a, b, rise in ((back,-right,-left,.59),(alley,-rear+.27,-front-.27,.59),
                          (street,left,-1.34,.59),(street,1.34,2.025,.87),
                          (street,2.025,end+2.99,1.16),(street,end+2.99,end+3.77,.87),
                          (street,end+3.77,end+rear-cz-.27,.59)):
        top = deck+rise
        cuts = [l for l,r in spans(f,a,b)] + [b]
        for mat,inner,outer,lo,hi in ((stucco,-.27,0,deck,top),(stone,-.314,.086,top,top+.105)):
            ring = [f(u,0,outer)[::2] for u in cuts] + [f(u,0,inner)[::2] for u in reversed(cuts)]
            m.prism(mat,ring,lo,hi)
    for a,b in ((left,-1.341),(1.389,end+rear-cz)):
        trim(stone,street,a,b,roof-.164,roof-.027,0,.259)
        trim(clay,street,a,b,deck+.102,deck+.208,0,.081)
    trim(blush,street,2.024,end+2.99,deck+.50,deck+.949,0,.045)
    for h in (.551,.733):
        trim(stone,street,2.15,end+2.861,deck+h,deck+h+.069,.044,.133)

    for x in (-7.66,-6.18,-4.70,-3.22,-1.74,-.26,1.22,2.70,4.18,5.66,7.14):
        z0 = front+.28 if x < cx else cz-((radius-.28)**2-(x-cx)**2)**.5
        m.box(iron,(x,deck+.004,(z0+rear-.27)/2),(.031,.01,rear-.27-z0))
    for x,z,w,d in ((4.86,-1.91,2.82,1.185),(-5.09,2.21,1.73,2.24),(-3.34,-4.25,.84,.83)):
        m.box(tar,(x,deck+.013,z),(w,.026,d))

    # The stair comes out on the roof behind the front crest.
    m.box(blush,(0,deck+1.205,-4.18),(3.06,2.41,4.42))
    m.box(pine,(0,deck+2.455,-4.18),(3.27,.111,4.63))
    m.box(tin,(0,deck+2.54,-4.18),(3.35,.067,4.71))
    m.box(iron,(.51,deck+1.113,-1.911),(1.18,2.226,.128))
    m.box(pine,(.51,deck+1.061,-1.828),(1.02,2.122,.086))
    m.box(brass,(.862,deck+1.017,-1.741),(.195,.034,.105))
    for sign in (-1,1):
        for z in (-3.312,-4.987):
            m.box(iron,(sign*1.554,deck+1.64,z),(.105,.993,1.325))
            m.box(sky,(sign*1.61,deck+1.64,z),(.022,.886,1.188))
            m.box(pine,(sign*1.62,deck+1.64,z),(.058,.907,.052))
            m.box(stone,(sign*1.58,deck+1.091,z),(.317,.116,1.484))
    for x,z,h in ((-6.38,-2.14,1.06),(-6.38,1.47,.84),(6.16,4.57,1.52),(5.64,4.57,1.08)):
        m.cyl(iron,(x,deck+.115,z),.257,.23,10,.17)
        m.cyl(tin,(x,deck+(h+.18)/2,z),.125,h-.18,10)
        m.cyl(iron,(x,deck+h,z),.153,.103,10)
        m.cyl(tin,(x,deck+h+.113,z),.229,.138,10,.072)
    for x,z in ((-6.42,4.73),(5.91,-2.40)):
        m.box(base,(x,deck+.108,z),(1.65,.216,1.436))
        m.box(tin,(x,deck+.616,z),(1.52,.823,1.29))
        m.box(iron,(x,deck+.619,z-.656),(1.27,.614,.041))
        for i in range(5):
            m.box(tin,(x,deck+.372+i*.123,z-.681),(1.33,.047,.124))
        m.cyl(iron,(x,deck+1.039,z),.48,.036,16)
        for i in range(-3,4):
            m.box(tin,(x,deck+1.062,z+.112*i),(.93-.035*i*i,.024,.038))
        m.box(tin,(x-.91,deck+.522,z),(.33,.405,.414))
        m.box(tin,(x-1.11,deck+.362,z),(.414,.724,.421))
    # The old receiving aerial still stands on the chimney at the west wall.
    m.box(clay,(-8.109,deck+.881,1.67),(1.268,1.762,.966))
    m.box(stone,(-8.109,deck+1.791,1.67),(1.388,.136,1.069))
    for x in (-8.424,-7.794):
        m.cyl(tar,(x,deck+1.922,1.67),.176,.176,10)
    m.box(iron,(-7.431,deck+2.18,1.67),(.067,3.94,.067))
    for y in (.402,1.436):
        m.box(tin,(-7.48,deck+y,1.67),(.214,.074,.142))
    for h in (3.45,3.96):
        m.box(iron,(-7.431,deck+h,1.47),(.046,.044,1.998))
        for i in range(5):
            m.box(tin,(-7.431,deck+h+.046,.567+.45*i),(.555+.249*i,.048,.045))

    # Yard door, meter cupboard and the paired rain leaders on the lane.
    edge(base,back,-.67,.67,.035,2.32,0,-.415,"lrt")
    box(base,back,0,.033,-.114,1.34,.066,.62)
    box(iron,back,0,1.189,-.451,1.34,2.268,.096)
    trim(pine,back,-.603,.603,.067,2.232,-.403,-.346)
    trim(iron,back,-.417,.417,1.246,2.062,-.346,-.311)
    for i in range(7):
        box(tin,back,0,1.324+i*.106,-.286,.792,.041,.067)
    box(brass,back,-.492,1.114,-.286,.169,.038,.128)
    box(tin,back,0,2.39,.24,1.78,.14,.67)
    for x in (-.731,.731):
        m.beam(iron,back(x,2.389,.538),back(x,2.812,0),.052)
    for u in (-2.03,-1.34):
        box(tin,alley,u,1.454,.158,.622,1.06,.312)
        trim(iron,alley,u-.271,u+.271,1.013,1.917,.306,.337)
        for i in range(3):
            y = 1.191+i*.28
            box(tin,alley,u,y,.355,.474,.246,.059)
            box(room,alley,u+.035,y+.047,.401,.296,.071,.061)
            box(iron,alley,u-.167,y-.029,.408,.048,.099,.071)
        for y, h in ((.543,.926),(2.329,.703)):
            box(iron,alley,u+.106,y,.144,.069,h,.064)
    box(iron,alley,-1.48,2.691,.144,1.03,.069,.069)
    for f,u in ((alley,1.73),(back,-5.767),(back,5.996),(street,end+7.49)):
        box(tin,f,u,deck+.057,.168,.364,.326,.349)
        x,z = f(u,0,.161)[::2]
        m.cyl(tin,(x,(roof+.28)/2,z),.069,roof-.28,8)
        m.beam(tin,f(u,.33,.161),f(u,.146,.364),.124)
        for y in levels[:-1]:
            box(iron,f,u,y+.825,.133,.166,.064,.238)
    for f,u,w in ((street,-7.03,1.59),(street,-3.734,1.625),(street,end+4.31,1.25),
                  (back,-2.61,1.30),(back,2.718,1.22),(alley,-5.40,1.22)):
        trim(iron,f,u-w/2,u+w/2,.157,.394,.071,.119)
        for i in range(3):
            box(tin,f,u,.21+i*.067,.134,w-.065,.019,.053)

    # Residents added individual coolers, canvas shades and window boxes.
    for f,row,u in ((street,1,-7.52),(street,3,-4.20),(street,4,end+4.81),
                    (street,2,end+8.29),(back,2,-6.59),(back,4,2.307),(alley,1,5.732)):
        y = levels[row]+.82
        box(tin,f,u,y+.271,.154,.781,.469,.724)
        trim(iron,f,u-.34,u+.34,y+.085,y+.453,.509,.542)
        for j in range(5):
            box(ivory,f,u,y+.123+j*.07,.551,.686,.031,.053)
        for s in (-.284,.284):
            m.beam(iron,f(u+s,y-.344,.025),f(u+s,y+.044,.428),.046)
            box(iron,f,u+s,y+.018,.228,.045,.055,.498)
    for f,row,u,w in ((street,2,-7.038,2.52),(street,4,-7.038,2.52),(street,1,-3.73,2.41),
                      (street,1,end+8.73,1.93),(street,3,end+8.73,1.93),(back,3,-2.57,1.825)):
        top = levels[row]+2.48
        box(iron,f,u,top-.46,.847,w,.049,.048)
        for s in (-1,1):
            pos = u+s*(w/2-.055)
            m.beam(iron,f(pos,top-.964,0),f(pos,top-.46,.841),.033)
            m.beam(iron,f(pos,top-.042,0),f(pos,top-.46,.841),.031)
        a,b = u-w/2,u+w/2
        for i, (l,r) in enumerate(((a,a+.123),(a+.123,a+.214),(a+.214,b-.214),
                                    (b-.214,b-.123),(b-.123,b))):
            shade = cotton if i % 2 else canvas
            m.quad(shade,f(l,top-.449,.88),f(l,top,.005),f(r,top,.005),f(r,top-.449,.88))
            panel(shade,f,l,r,top-.594,top-.449,.88)
    for f,row,u in ((street,0,-3.727),(street,3,-7.06),(street,1,end+4.39),(back,2,7.208)):
        y = levels[row]+.82 if row else 1.09
        box(clay,f,u,y+.126,.159,1.339,.252,.296)
        box(base,f,u,y+.251,.16,1.389,.068,.342)
        box(tar,f,u,y+.284,.159,1.31,.024,.293)
        for s in (-.489,.489):
            box(iron,f,u+s,y-.186,.096,.069,.297,.211)
            box(iron,f,u+s,y-.028,.182,.067,.067,.351)
        for i in range(5):
            x = u-.536+i*.265
            for j in range(7):
                t = 2*pi*j/7+i
                h = .387+.139*(1+sin(i+4*j))
                u,v = x+.112*cos(t),.159+.112*sin(t)
                mid = y+(.287+h)/2
                m.quad(leaf,f(x,y+.287,.159),f(u-.051*sin(t),mid,v+.051*cos(t)),
                       f(x+.224*cos(t),y+h,.159+.224*sin(t)),f(u+.051*sin(t),mid,v-.051*cos(t)))

    # Repaired render is slightly proud of the older wash. Short irregular
    # streaks mark water draining from the ends of the cast stone sills.
    for f,u,y,w,h in ((street,-5.39,.794,.65,1.81),(street,-2.126,.797,.52,.71),
                      (street,-8.582,6.69,.55,1.93),(street,end+3.156,.79,.43,1.19),
                      (street,end+5.61,6.829,.56,1.295),(alley,-1.671,.785,1.583,2.603),
                      (back,-1.21,.821,.79,.924),(back,4.613,9.285,1.287,.799)):
        panel(blush,f,u-w*.49,u+w*.46,y,y+h*.89,.009)
        panel(blush,f,u-w*.36,u+w*.45,y+h*.89,y+h,.009)
        panel(blush,f,u+w*.46,u+w*.55,y+h*.33,y+h*.76,.009)
    for f,u,row in ((street,-8.066,1),(street,-6.055,3),(street,-4.861,2),
                    (street,-2.672,4),(street,end+8.042,3),(back,-7.904,2),(alley,2.58,4)):
        y = levels[row]+.711+(.25 if f == alley else 0)
        for j,run in enumerate((.21,.382,.815,.43,.241)):
            x = u+j*.038
            m.tri(clay,f(x,y,.012),f(x+.037,y,.012),f(x+.013,y-run,.012))
