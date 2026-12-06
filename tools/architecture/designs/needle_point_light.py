"""Needle Point Light Station, a masonry sea light and its oilskin-green keeper's house."""

from math import ceil, cos, pi, radians, sin, tau


TITLE = "Маяк Needle Point"
CATEGORY = "Инфраструктура"


def build(m):
    chalk = m.mat("Limewashed tower masonry", "#f2eddb", .84, finish="plaster")
    wash = m.mat("Salt streaks in old limewash", "#d8d8c8", .90, finish="plaster")
    salt = m.mat("Weathered limestone dressings", "#cbbfa5", .83, finish="concrete")
    rock = [m.mat("Bedded headland granite " + str(i), color, .90, finish="concrete")
            for i, color in enumerate(("#817e74", "#989284", "#aba38e"))]
    grit = m.mat("Shell gravel", "#c5b99c", .95, finish="concrete")
    path = m.mat("Buff concrete walkway", "#d2c8b3", .90, finish="concrete")
    ink = m.mat("Deep channel green iron", "#294a49", .53, .42)
    green = m.mat("Tide green enamel", "#326766", .48, .24)
    copper = [m.mat("Patinated copper sheets " + str(i), color, .52, .43)
              for i, color in enumerate(("#51877c", "#689487", "#5c8b7d"))]
    brass = m.mat("Rubbed brass", "#bb985a", .37, .66)
    night = m.mat("Recess shadow and felt", "#36484a", .79)
    clear = m.mat("Clear storm glazing", "#b3d8d2", .12, .09, alpha=.13)
    prism = m.mat("Fresnel crown glass", "#e4f2dc", .14, .12, emission=.22, alpha=.81)
    edge = m.mat("Fresnel prism edges", "#83b9aa", .19, .23, emission=.14)
    lamp = m.mat("Operating lamp mantle", "#ffe2a0", .28, emission=.95)
    siding = [m.mat("Fog green weatherboard " + str(i), color, .80, finish="wood")
              for i, color in enumerate(("#b5c5b6", "#afc0af", "#b9c9b9"))]
    white = m.mat("Linseed ivory joinery", "#f1e8ce", .71, finish="wood")
    shutter = m.mat("Oilskin green shutter paint", "#53766a", .69, finish="wood")
    fir = m.mat("Silvered Douglas fir", "#9e8d73", .86, finish="wood")
    ironroof = [m.mat("Oxide red roof pan " + str(i), color, .65, .21)
                for i, color in enumerate(("#9e5341", "#ad614b", "#a55846"))]
    brick = m.mat("Chimney clinker", "#9b6150", .87, finish="brick")
    sash = m.mat("Storm sash reflections", "#729496", .19, .27)

    # In a facade frame, u follows the face and d measures out from its surface.
    def pt(frame, u, y, d):
        x, z, angle = frame
        a = radians(angle)
        return x + u*cos(a) + d*sin(a), y, z + u*sin(a) - d*cos(a)

    def block(mat, frame, u, y, d, width, height, depth):
        m.box(mat, pt(frame, u, y, d), (width, height, depth), -frame[2])

    # The low granite knuckle carries the houses. Its front edge opens at the path stairs.
    shore = [(-8.98, -2.05), (-8.23, -3.49), (-6.40, -4.69), (-4.65, -5.02),
             (-2.03, -4.83), (-1.84, -4.62), (.15, -4.62), (.51, -4.90),
             (3.77, -4.67), (6.53, -4.08), (8.25, -2.92), (9.17, -.85),
             (9.12, 1.34), (9.43, 3.43), (8.42, 4.93), (6.50, 5.57),
             (2.79, 5.74), (-.80, 5.31), (-3.81, 5.94), (-6.49, 5.63),
             (-7.81, 4.70), (-9.10, 2.71), (-8.71, .86)]
    base = [(x*1.04, 0, z*1.04) for x, z in shore]
    ledge = [(x*(1.025 + .012*sin(i*3.1)), .16 + .13*(.5+.5*cos(i*2.7)),
              z*(1.022+.012*cos(i*2.5))) for i, (x, z) in enumerate(shore)]
    rim = [(x, .48, z) for x, z in shore]
    for i in range(len(shore)):
        j = (i+1) % len(shore)
        for lower, upper, palette in ((base, ledge, (0, 0, 1)), (ledge, rim, (1, 2, 1, 0))):
            m.tri(rock[palette[i % len(palette)]], lower[i], upper[i], upper[j])
            m.tri(rock[palette[(i+1) % len(palette)]], lower[i], upper[j], lower[j])
    m.prism(grit, shore, .479, .50)
    walkway = [(-1.85,-4.75), (.15,-4.75), (.15,-4.33), (4.95,-4.33),
               (4.95,-3.04), (3.43,-3.04), (3.43,-3.49), (-3.93,-3.49),
               (-3.93,-1.80), (-5.53,-1.80), (-5.53,-4.33), (-1.85,-4.33)]
    m.prism(path, walkway, .495, .555)
    for i in range(3):
        top = (i+1)*.185
        m.box(path, (-.85, top/2, -5.65+i*.36), (2.0, top, .36))
    for x in (-5.32,-3.72,-2.16,-.48,1.16,2.79):
        m.box(rock[1], (x,.5555,-3.91), (.016,.002,.82))

    tx, tz = -4.73, 1.12

    def polar(a, y, r):
        return tx + r*sin(a), y, tz - r*cos(a)

    def turned(mat, y0, y1, r0, r1=None, sides=32):
        m.cyl(mat, (tx,(y0+y1)/2,tz), r0, y1-y0, sides, r0 if r1 is None else r1)

    def belt(mat, y0, y1, r0, r1, n=48, phase=0):
        for i in range(n):
            a, b = phase+tau*i/n, phase+tau*(i+1)/n
            m.quad(mat, polar(a,y0,r0), polar(a,y1,r1), polar(b,y1,r1), polar(b,y0,r0))

    # The openings turn with the spiral stair. Their sills, jambs and heads reach the
    # recessed joinery. Actual breaks in the tower shell keep the reveal visible at an angle.
    count = 48
    taper = ((.50,2.99),(.91,2.88),(1.39,2.75),(4.5,2.55),(9.0,2.27),
             (13.5,2.03),(16.35,1.91),(17.12,1.91))

    def radius(y):
        for (lo, r0), (hi, r1) in zip(taper,taper[1:]):
            if y <= hi:
                return r0+(r1-r0)*(y-lo)/(hi-lo)
        return taper[-1][1]

    cuts = [(-2,4,.93,3.65), (10,3,4.55,5.82), (25,3,6.68,7.95),
            (40,3,8.82,10.09), (5,3,10.96,12.23), (20,3,13.10,14.37),
            (35,3,15.24,16.43)]
    levels = sorted({y for y, _ in taper} | {y for _, _, lo, hi in cuts for y in (lo,hi)})
    for lo, hi in zip(levels, levels[1:]):
        for i in range(count):
            if any(lo >= y0 and hi <= y1 and (i-start) % count < width
                   for start,width,y0,y1 in cuts):
                continue
            a, b = tau*i/count, tau*(i+1)/count
            mat = salt if hi <= .93 else chalk
            m.quad(mat, polar(a,lo,radius(lo)), polar(a,hi,radius(hi)),
                   polar(b,hi,radius(hi)), polar(b,lo,radius(lo)))
    # Staggered ashlar at the spray line and a projecting drip stop at the spring of the shaft.
    for row,(lo,hi) in enumerate(((.515,.701),(.716,.909))):
        for i in range(24):
            a,b = tau*(i+.5*row)/24+.005,tau*(i+1+.5*row)/24-.005
            stone = rock[2] if (i+3*row)%9 in (0,1) else salt
            m.quad(stone,polar(a,lo,radius(lo)+.028),polar(a,hi,radius(hi)+.032),
                   polar(b,hi,radius(hi)+.032),polar(b,lo,radius(lo)+.028))
    for i in range(2,count-2):
        a,b = tau*i/count,tau*(i+1)/count
        m.quad(salt,polar(a,1.29,radius(1.29)),polar(a,1.35,radius(1.35)+.052),
               polar(b,1.35,radius(1.35)+.052),polar(b,1.29,radius(1.29)))
        m.quad(chalk,polar(a,1.35,radius(1.35)+.052),polar(a,1.395,radius(1.395)),
               polar(b,1.395,radius(1.395)),polar(b,1.35,radius(1.35)+.052))
    for idx, (start, width, lo, hi) in enumerate(cuts):
        frame = (tx,tz,(start+width/2)*360/count)
        half = pi*width/count
        ul, uh = radius(lo)*sin(half), radius(hi)*sin(half)
        dl, dh = radius(lo)*cos(half), radius(hi)*cos(half)
        back = dh-.22
        for s in (-1,1):
            outer_low, outer_high = pt(frame,s*ul,lo,dl), pt(frame,s*uh,hi,dh)
            inner_low, inner_high = pt(frame,s*ul,lo,back), pt(frame,s*uh,hi,back)
            if s > 0:
                m.quad(salt, outer_low,inner_low,inner_high,outer_high)
            else:
                m.quad(salt, outer_high,inner_high,inner_low,outer_low)
        for y, up in ((lo,True),(hi,False)):
            for i in range(start,start+width):
                a, b = tau*i/count, tau*(i+1)/count
                center = radians(frame[2])
                inside = [pt(frame,radius(y)*sin(t-center),y,back) for t in (a,b)]
                face = (polar(a,y,radius(y)),inside[0],inside[1],polar(b,y,radius(y)))
                m.quad(salt, *(face if up else reversed(face)))
        if idx == 0:
            # A stone arch with individually cut voussoirs and an actual glazed fanlight.
            spring, ri, ro = 3.04, .595, .835
            front_d = (dl+dh)/2+.05
            block(night,frame,0,(lo+hi)/2,back-.045,2*ul+.06,hi-lo+.05,.09)
            fan = [(tx, spring)] + [(tx+ri*cos(i*pi/16),spring+ri*sin(i*pi/16)) for i in range(17)]
            m.profile(sash,fan,tz-back-.028,tz-back-.007)
            for i in range(11):
                a, b = pi*i/11+.006, pi*(i+1)/11-.006
                outer = ro+(.05 if i==5 else 0)
                ring = [(tx+r*cos(t),spring+r*sin(t)) for r,t in ((ri,a),(outer,a),(outer,b),(ri,b))]
                m.profile(chalk if i==5 else salt,ring,tz-front_d-.055,tz-back+.06)
            for s in (-1,1):
                block(salt,frame,s*(ro+ri)/2,(lo+spring)/2,(front_d+back)/2,
                      ro-ri,spring-lo,front_d-back+.09)
                block(chalk,frame,s*.735,spring-.035,front_d-.08,.31,.13,.34)
            block(green,frame,0,(lo+spring)/2,back+.023,1.17,spring-lo,.04)
            for i in range(6):
                block(ink,frame,-.48+.192*i,1.96,back+.047,.014,1.97,.012)
            block(ink,frame,0,spring,back+.040,1.22,.075,.05)
            for a in (pi/4,pi/2,3*pi/4):
                m.beam(brass,pt(frame,0,spring,back+.049),
                       pt(frame,ri*cos(a),spring+ri*sin(a),back+.049),.024)
            block(brass,frame,.424,1.98,back+.067,.06,.22,.036)
            block(brass,frame,.380,2.01,back+.095,.12,.028,.045)
            continue
        mid, h, w = (hi+lo)/2,hi-lo,2*ul
        block(night,frame,0,mid,back-.034,w+.06,h+.06,.07)
        block(sash,frame,0,mid,back+.004,w-.065,h-.065,.022)
        for side in (-1,1):
            block(white,frame,side*(w/2-.022),mid,back+.045,.069,h+.025,.095)
        for y in (lo,mid+.06,hi):
            block(white,frame,0,y,back+.056,w+.06,.066,.094)
        block(white,frame,0,mid,back+.049,.034,h,.067)
        block(salt,frame,0,lo-.035,dl-.05,w+.24,.12,.32)
        block(chalk,frame,0,hi+.057,dh-.055,w+.20,.14,.27)
        for side in (-1,1):
            a = radians(frame[2]) + side*half
            y0, y1 = lo-.31-.12*((idx+(side+1)//2)%3),lo-.082
            m.quad(wash,polar(a-.012,y0,radius(y0)+.008),polar(a-.030,y1,radius(y1)+.012),
                   polar(a+.030,y1,radius(y1)+.012),polar(a+.008,y0,radius(y0)+.008))
    for z, top, depth in ((-2.915,.7425,.35),(-2.21,.93,1.06)):
        m.box(salt,(tx,(.53+top)/2,z),(1.65,top-.53,depth))

    # A coved corbel table carries the iron gallery. Radial saddles tie into the soffit.
    for lo, hi, r0, r1, mat in ((16.69,16.83,1.93,2.01,green),(16.83,17.04,2.01,2.01,green),
                                (17.04,17.17,2.01,2.16,salt),(17.17,17.48,2.16,2.34,chalk),
                                (17.48,17.71,2.34,2.78,chalk),(17.71,17.82,2.78,2.89,ink)):
        belt(mat,lo,hi,r0,r1)
    turned(green,17.82,17.97,2.89,sides=48)
    for i in range(12):
        a = tau*i/12
        m.beam(ink,polar(a,17.18,2.04),polar(a,17.83,2.82),.12,.15)
    for i in range(24):
        a, b = tau*i/24,tau*(i+1)/24
        m.beam(ink,polar(a,17.97,2.80),polar(a,19.01,2.80),.056,.065)
        for y, gauge in ((18.09,.068),(18.48,.046),(18.98,.068)):
            m.beam(green if y==18.98 else ink,polar(a,y,2.80),polar(b,y,2.80),gauge)
        if i % 2 == 0:
            m.beam(brass,polar(a,18.91,2.80),polar(a,19.04,2.80),.082)

    # The twelve clear storm panes are single sheets. The lower solid drum incorporates
    # an access leaf at the east and vent grilles in the cast-iron panels.
    sides, shift, lr = 12,-pi/12,1.69
    turned(ink,17.97,18.08,1.76,sides=sides)
    for i in range(sides):
        a, b = shift+tau*i/sides, shift+tau*(i+1)/sides
        frame = (tx,tz,i*360/sides)
        d = lr*cos(pi/sides)
        m.quad(green,polar(a,18.07,lr),polar(a,18.68,lr),polar(b,18.68,lr),polar(b,18.07,lr))
        m.quad(clear,polar(a,18.68,lr),polar(a,20.86,lr),polar(b,20.86,lr),polar(b,18.68,lr))
        m.beam(ink,polar(a,18.02,lr),polar(a,20.94,lr),.064,.079)
        for y, thick in ((18.10,.080),(18.67,.075),(20.87,.11)):
            m.beam(ink,polar(a,y,lr),polar(b,y,lr),thick,.09)
        if i == 3:
            block(ink,frame,0,18.37,d+.024,.70,.46,.046)
            block(brass,frame,.28,18.84,d+.065,.034,.23,.043)
        elif i % 2 == 0:
            block(ink,frame,0,18.37,d+.018,.53,.27,.045)
            for j in range(3):
                block(copper[0],frame,0,18.29+j*.079,d+.05,.46,.035,.057)
        if i in (1,4,7,10):
            m.beam(green,polar(a,18.71,lr),polar(b,20.83,lr),.034,.046)

    # Rotating four-panel optic. The crown and foot have annular prisms. Between them
    # four bull's-eyes have concentric stepped refracting faces around the lamp.
    turned(ink,17.98,18.45,.49,.28)
    turned(brass,18.44,18.62,.30,.56)
    turned(ink,18.62,18.77,.57)
    turned(brass,18.77,18.85,.57,.53)
    focal = 19.68
    turned(brass,18.84,focal-.28,.115)
    turned(lamp,focal-.32,focal+.04,.20,.27,20)
    turned(lamp,focal+.04,focal+.26,.27,.12,20)
    for sign in (-1,1):
        for i in range(4):
            dist0 = .49+i*.084
            radius0, radius1 = .76-i*.066,.76-(i+1)*.066
            y0, y1 = focal+sign*dist0,focal+sign*(dist0+.084)
            if sign > 0:
                belt(edge,y0,y0+.018,radius0-.038,radius0+.022,32)
                belt(prism,y0+.018,y1,radius0+.022,radius1-.038,32)
            else:
                belt(prism,y1,y0-.018,radius1-.038,radius0+.022,32)
                belt(edge,y0-.018,y0,radius0+.022,radius0-.038,32)
        turned(brass,focal+sign*.831-.022,focal+sign*.831+.022,.525,sides=32)
    for angle in (0,90,180,270):
        frame = (tx,tz,angle)
        def lens(r, a, d):
            return pt(frame,r*cos(a),focal+r*sin(a),d)
        for ring in range(6):
            inner, outer = .115+ring*.077,.115+(ring+1)*.077
            crest = .86-.118*(ring/6)**1.5
            next_crest = .86-.118*((ring+1)/6)**1.5
            for i in range(24):
                a,b = tau*i/24,tau*(i+1)/24
                m.quad(prism,lens(inner,a,crest),lens(inner,b,crest),
                       lens(outer,b,crest-.065),lens(outer,a,crest-.065))
                m.quad(edge,lens(outer,a,crest-.065),lens(outer,b,crest-.065),
                       lens(outer,b,next_crest),lens(outer,a,next_crest))
        for i in range(24):
            a,b = tau*i/24,tau*(i+1)/24
            m.tri(lamp,lens(0,0,.89),lens(.115,b,.86),lens(.115,a,.86))
            m.quad(brass,lens(.577,a,.742),lens(.577,b,.742),lens(.603,b,.713),lens(.603,a,.713))
        a = radians(angle+45)
        m.beam(brass,polar(a,focal-.79,.56),polar(a,focal-.48,.83),.045)
        m.beam(brass,polar(a,focal-.48,.83),polar(a,focal+.48,.83),.045)
        m.beam(brass,polar(a,focal+.48,.83),polar(a,focal+.79,.56),.045)

    # Folded sheets stop at an open louvred ventilator under a separate rain cap.
    turned(ink,20.86,20.99,1.90,sides=24)
    roof_sections = ((20.99,1.92),(21.14,1.82),(21.63,1.26),(22.02,.66),(22.13,.37))
    for i in range(sides):
        a,b = shift+tau*i/sides,shift+tau*(i+1)/sides
        for (lo,r0),(hi,r1) in zip(roof_sections,roof_sections[1:]):
            m.quad(copper[(i//4+i)%3],polar(a,lo,r0),polar(a,hi,r1),polar(b,hi,r1),polar(b,lo,r0))
            m.beam(copper[1],polar(a,lo+.018,r0),polar(a,hi+.018,r1),.037,.033)
    turned(ink,22.11,22.51,.24,sides=20)
    for i in range(3):
        y = 22.15+i*.105
        turned(copper[1],y,y+.052,.39,.31,20)
    turned(copper[0],22.49,22.57,.48,.48,20)
    turned(copper[1],22.57,22.80,.48,.13,20)
    turned(brass,22.80,22.96,.117,.086,16)
    turned(ink,22.96,23.34,.058,.018,12)

    # The keeper's cottage has real lapped boards across pierced timber walls. All four
    # elevations use the same local joinery, including both vents in the gable ends.
    hx,hz,cx,cz = 3.62,2.52,4.18,1.18
    deck,eave,ridge = .94,3.91,5.81
    hf = (cx,cz-hz,0)
    faces = [(hf,hx,False,[(-2.12,1.23,1.55,3.07,"sash"),(.02,1.03,deck,3.10,"door"),
                           (2.12,1.23,1.55,3.07,"sash")]),
             ((cx+hx,cz,90),hz,True,[(-.83,1.05,1.53,3.04,"sash"),(.83,1.05,1.53,3.04,"sash"),
                                      (0,1.01,4.32,4.90,"vent")]),
             ((cx,cz+hz,180),hx,False,[(-2.05,1.28,1.59,3.07,"sash"),(.18,1.13,1.59,3.07,"sash"),
                                       (2.36,.94,deck,3.05,"door")]),
             ((cx-hx,cz,-90),hz,True,[(.20,1.22,1.65,3.06,"sash"),(0,1.01,4.32,4.90,"vent")])]
    m.box(rock[1],(cx,.69,cz),(hx*2+.07,.40,hz*2+.07))
    m.box(salt,(cx,.875,cz),(hx*2+.15,.13,hz*2+.15))
    for frame,half,gable,holes in faces:
        top = ridge if gable else eave
        board = .168
        courses = [deck+i*board for i in range(ceil((top-deck)/board))]
        stops = sorted({*courses,top,eave,*(v for _,_,lo,hi,_ in holes for v in (lo,hi))})
        for lo,hi in zip(stops,stops[1:]):
            row = int((lo-deck+.0001)/board)
            def bound(y):
                return half if y<=eave else half*(ridge-y)/(ridge-eave)
            active = sorted((u-w/2,u+w/2) for u,w,y0,y1,_ in holes if y0<=lo and hi<=y1)
            spans = zip([-half]+[end for _,end in active], [start for start,_ in active]+[half])
            for left,right in spans:
                l0,r0 = max(left,-bound(lo)),min(right,bound(lo))
                l1,r1 = max(left,-bound(hi)),min(right,bound(hi))
                if r0<=l0 or r1<l1:
                    continue
                d0,d1 = (.049-.034*(y-courses[row])/board for y in (lo,hi))
                mat = siding[(row//3+row)%3]
                a,b,c,d = pt(frame,l0,lo,d0),pt(frame,l1,hi,d1),pt(frame,r1,hi,d1),pt(frame,r0,lo,d0)
                if r1-l1<.0001:
                    m.tri(mat,a,b,d)
                else:
                    m.quad(mat,a,b,c,d)
                if abs(lo-courses[row])<.0001:
                    m.quad(siding[1],pt(frame,l0,lo,.012),a,d,pt(frame,r0,lo,.012))
        for u,w,lo,hi,kind in holes:
            mid,h = (lo+hi)/2,hi-lo
            block(night,frame,u,mid,-.097,w+.094,h+.08,.078)
            if kind=="vent":
                for i in range(5):
                    block(shutter,frame,u,lo+.061+i*.111,-.002,w-.05,.061,.10)
            elif kind=="door":
                block(shutter,frame,u,mid,-.041,w-.032,h-.016,.069)
                block(sash,frame,u,hi-.52,.003,w-.21,.73,.027)
                for x in (-1,1):
                    block(green,frame,u+x*(w/2-.090),mid+.02,.020,.071,h-.06,.083)
                for y in (lo+.17,hi-.92,hi-.13):
                    block(green,frame,u,y,.018,w-.15,.095,.075)
                block(brass,frame,u+w*.34,lo+1.00,.065,.044,.16,.045)
            else:
                block(sash,frame,u,mid,-.058,w-.025,h-.018,.034)
                for y in (lo+.035,mid+.075,hi-.035):
                    block(white,frame,u,y,-.012,w-.015,.068,.084)
                block(white,frame,u,mid,-.025,.040,h,.059)
            for s in (-1,1):
                block(white,frame,u+s*w/2,mid,.008,.113,h+.101,.255)
            block(white,frame,u,hi+.039,.030,w+.24,.135,.27)
            block(shutter,frame,u,hi+.116,.06,w+.30,.034,.29)
            if kind!="door":
                block(white,frame,u,lo-.027,.058,w+.23,.105,.32)
            if frame==hf and kind=="sash":
                for s in (-1,1):
                    center = u+s*(w/2+.34)
                    block(shutter,frame,center,mid,.091,.47,h,.085)
                    for j in range(7):
                        block(green,frame,center,lo+.18+j*.188,.145,.384,.055,.049)
        for s in (-1,1):
            block(white,frame,s*(half-.046),(deck+eave)/2,.054,.127,eave-deck,.134)

    def roof(x0,x1,z0,z1,y0,y1,n,thick):
        # z increases from the near eave towards the far one, giving both pitches consistent normals.
        m.quad(fir,(x0,y0-thick,z0),(x1,y0-thick,z0),(x1,y1-thick,z1),(x0,y1-thick,z1))
        for x in (x0,x1):
            face = ((x,y0-thick,z0),(x,y1-thick,z1),(x,y1,z1),(x,y0,z0))
            m.quad(white,*(face if x==x0 else reversed(face)))
        for z,y,front in ((z0,y0,True),(z1,y1,False)):
            face = ((x0,y-thick,z),(x0,y,z),(x1,y,z),(x1,y-thick,z))
            m.quad(white,*(face if front else reversed(face)))
        for i in range(n):
            a,b = x0+(x1-x0)*i/n,x0+(x1-x0)*(i+1)/n
            m.quad(ironroof[(i+i//3)%3],(a,y0,z0),(a,y1,z1),(b,y1,z1),(b,y0,z0))
            m.beam(ironroof[1],(a,y0+.013,z0),(a,y1+.013,z1),.036,.040)

    xa,xb,za,zb = cx-hx-.27,cx+hx+.27,cz-hz-.31,cz+hz+.31
    roof(xa,xb,za,cz,eave-.12,ridge+.15,15,.135)
    roof(xa,xb,cz,zb,ridge+.15,eave-.12,15,.135)
    m.box(ironroof[1],(cx,ridge+.16,cz),(xb-xa+.04,.095,.105))
    stack_x,stack_z = 6.43,2.06
    m.box(brick,(stack_x,5.75,stack_z),(.66,1.69,.55))
    m.box(salt,(stack_x,6.50,stack_z),(.76,.11,.65))
    m.box(night,(stack_x,6.58,stack_z),(.55,.05,.44))
    for s in (-1,1):
        m.box(brick,(stack_x+s*.30,6.62,stack_z),(.096,.14,.58))
        m.box(brick,(stack_x,6.62,stack_z+s*.25),(.51,.14,.089))
    # The front stair lands in the open interval between the veranda rails.
    porch_front,porch_rear = -3.02,cz-hz+.04
    m.box(ink,(cx,.78,(porch_front+porch_rear)/2),(7.20,.17,porch_rear-porch_front))
    for i in range(9):
        z = porch_front+(i+.5)*(porch_rear-porch_front)/9
        m.box(fir,(cx,.897,z),(7.2,.086,(porch_rear-porch_front)/9-.006))
    for z,top,depth in ((-3.50,.684,.32),(-3.18,.812,.32)):
        m.box(salt,(cx,(.550+top)/2,z),(1.52,top-.55,depth))
    for x in (.77,3.07,5.29,7.59):
        m.box(white,(x,2.04,-2.89),(.128,2.20,.128))
        m.box(shutter,(x,1.11,-2.89),(.166,.34,.166))
        m.box(white,(x,3.02,-2.89),(.196,.17,.196))
        for dx in (-.33,.33):
            if .56 <= x+dx <= 7.80:
                m.beam(white,(x,2.77,-2.89),(x+dx,3.12,-2.89),.079,.089)
    for a,b in ((.77,3.07),(5.29,7.59)):
        for y in (1.10,1.78):
            m.box(shutter,((a+b)/2,y,-2.89),(b-a,.075,.10))
        for i in range(8):
            x = a+(i+1)*(b-a)/9
            m.box(white,(x,1.43,-2.89),(.05,.64,.06))
    m.box(white,(cx,3.105,-2.89),(7.29,.19,.16))
    roof(.40,7.95,-3.17,-1.23,3.25,3.80,13,.115)
    m.box(green,(cx,3.095,-3.178),(2.18,.245,.068))
    m.sign("NEEDLE POINT",(cx,3.095,-3.217),1.92,.150,color="#f5ebc7")
    for s in (-1,1):
        m.box(brass,(cx+s*1.02,3.095,-3.217),(.035,.035,.012))
    for y,mat,size in ((2.65,ink,(.19,.25,.16)),(2.64,lamp,(.129,.15,.167)),(2.79,ink,(.22,.05,.21))):
        block(mat,hf,.80,y,.135,*size)
    for i in range(2):
        height=.69+i*.125
        m.box(salt,(cx-2.36,(.50+height)/2,4.46-.31*i),(1.28,height-.50,.32))
    m.box(salt,(cx-2.36,.718,3.89),(1.28,.444,.49))

    # A slatted windbreak shields the keeper's back door and its little lee yard.
    wind_pts = [(8.57,.98),(8.62,2.50),(8.49,4.08),(7.12,4.85),(5.55,4.88)]
    for i,(x,z) in enumerate(wind_pts):
        top = 1.86+.25*min(i,2)
        m.box(shutter,(x,(.50+top)/2,z),(.125,top-.50,.125))
        if i==0:
            continue
        xa,za = wind_pts[i-1]
        for j in range(7):
            t = (j+.5)/7
            prev = 1.86+.25*min(i-1,2)
            m.beam(fir,(xa,.60+(prev-.60)*t,za),(x,.60+(top-.60)*t,z),.069,.127)
