"""Two folding teak sunbeds at Brisa. Local -Z points down the beach to the water."""
from math import cos, hypot, pi, radians, sin, tau

TITLE = "Пляжные шезлонги Brisa"
CATEGORY = "Скамьи и отдых"

# X, Z, yaw in degrees, back incline from horizontal, headrest offset.
CHAIRS = ((-1.071, -.047, 6.7, 26., .007), (1.372, .056, -5.3, 39., -.012))
TOE, PIVOT, AXIS, BACK = -1.125, .171, .374, .852
SIDE, CLOTH = .356, .337
TABLE_X, TABLE_Z, TABLE_Y = -.344, -.353, .512
SHADE_X, SHADE_Z, SPOKES = 1.834, 1.531, 12


def _place(chair, u, y, v):
    x, z, yaw = chair[:3]
    c, s = cos(radians(yaw)), sin(radians(yaw))
    return x+c*u+s*v, y, z+c*v-s*u


def _back(chair, x, t, out):
    """The back's local normal points up and towards the foot of the chair."""
    a = radians(chair[3])
    return _place(chair, x, AXIS+t*sin(a)+out*cos(a), PIVOT+t*cos(a)-out*sin(a))


# The canopy is entirely overhead. The round mast and the table have separate
# footprints, leaving the passage on the right of the pole free at ground level.
COLLIDERS = [
    ((0,.028,0), (.337,.056,.337), 0),
    ((0,1.353,0), (.069,2.638,.069), 0),
    ((TABLE_X,.221,TABLE_Z), (.26,.442,.26), 0),
    ((TABLE_X,.477,TABLE_Z), (.43,.070,.391), 0),
    ((0,2.183,0), (3.119,.161,1.506), 0),
    ((0,2.207,0), (1.832,.207,2.588), 0),
    ((0,2.465,0), (2.24,.31,1.765), 0),
    ((0,2.686,0), (.773,.165,.662), 0),
]
for _chair in CHAIRS:
    _yaw = _chair[2]
    COLLIDERS.append((_place(_chair, 0,.325,-.207), (.747,.099,1.831), _yaw))
    for _s in (-1, 1):
        COLLIDERS.append((_place(_chair, _s*.331,.14,-.066), (.069,.28,1.432), _yaw))
        COLLIDERS.append((_place(_chair, _s*.385,.507,-.072), (.062,.18,.557), _yaw))
    # Three short horizontal boxes follow the slope of each backrest.
    for _i in range(3):
        _mid = BACK*(_i+.5)/3
        _angle = radians(_chair[3])
        COLLIDERS.append((_back(_chair, 0, _mid, .033), (.741, BACK*sin(_angle)/3+.067,
                                                         BACK*cos(_angle)/3+.024), _yaw))


def _turn(m, x, z, count, start, profile):
    """Turn a radial profile using smooth normals around each ring."""
    circle = [(sin(tau*k/count), cos(tau*k/count)) for k in range(count)]
    r, y = start
    low = [(x+r*u,y,z+r*v) for u, v in circle]
    for mat, radius, high_y in profile:
        high = [(x+radius*u, high_y, z+radius*v) for u, v in circle]
        length = hypot(high_y-y, radius-r)
        normals = [(u*(high_y-y)/length, (r-radius)/length, v*(high_y-y)/length) for u, v in circle]
        for j in range(count):
            i = j-1
            if r == 0:
                m.tri(mat, low[i], high[j], high[i])
            elif radius == 0:
                m.tri(mat, low[i], low[j], high[i])
            else:
                m._face(mat, (low[i],low[j],high[j],high[i]),
                        normals=(normals[i],normals[j],normals[j],normals[i]))
        low, r, y = high, radius, high_y


def _canopy(m, teak, gold, petrol, cream, azure):
    def point(i, r, f=0., vent=False, lower=0.):
        # The fabric hangs between bowed ribs. The small crown shades the vent.
        a = tau*i/SPOKES
        b = a+tau/SPOKES
        drape = sin(pi*f)
        y = 2.704 - .253*r - .281*r*r - .031*r*drape
        if vent:
            y = 2.796 - .485*r - .017*r*drape
        q = r*(1.+.008*drape)
        return (q*SHADE_X*((1-f)*sin(a)+f*sin(b)), y+lower,
                q*SHADE_Z*((1-f)*cos(a)+f*cos(b)))

    # Edge binding follows each individual scallop rather than a flat ring.
    knots = (.023, .28, .648, .964, 1.)
    for i in range(SPOKES):
        cloth, hem = (azure,cream) if i%2 else (cream,azure)
        for k in range(3):
            a, b = (.023,.28,.648,1.)[k:k+2]
            m.beam(teak, point(i,a,lower=-.016), point(i,b,lower=-.016), .019, .025)
        m.beam(teak, point(i,.027,vent=True,lower=-.013),
               point(i,.225,vent=True,lower=-.013), .012)
        p = point(i,.648,lower=-.039)
        m.beam(petrol, point(i,.031,lower=-.669), p, .017)
        m.box(gold, p, (.037,.034,.038))
        m.box(gold, point(i,1,lower=-.025), (.032,.047,.03))
        for j in range(6):
            a, b = j/6, (j+1)/6
            for k, (r, s) in enumerate(zip(knots,knots[1:])):
                m.quad(hem if k == 3 else cloth, point(i,r,a), point(i,s,a),
                       point(i,s,b), point(i,r,b))
            if j%2 == 0:
                # A shallow second tier is open around its lower edge.
                end = (j+2)/6
                m.quad(cloth, point(i,.021,a,True), point(i,.231,a,True),
                       point(i,.231,end,True), point(i,.021,end,True))
            def fringe(f):
                x,y,z = point(i,1.,f)
                bottom = y-.079-.082*sin(pi*f)
                return (x,y,z), (x*1.003,bottom+.019,z*1.003), (x*1.004,bottom,z*1.004)
            left,right = fringe(a),fringe(b)
            for k, mat in enumerate((cloth,hem)):
                m.quad(mat, left[k],left[k+1],right[k+1],right[k])

    # The spreading struts pivot on a sliding brass sleeve above head height.
    m.cyl(teak, (0,1.393,0), .032, 2.65, 16)
    _turn(m,0,0,16,(0.,0.), (
        (petrol,.191,0.), (petrol,.196,.033), (gold,.188,.051),
        (petrol,.078,.073), (petrol,.059,.139), (gold,.059,.165), (gold,.032,.17)))
    _turn(m,0,0,12,(.032,1.973), (
        (gold,.046,1.973), (gold,.046,2.014), (petrol,.068,2.025),
        (petrol,.068,2.058), (gold,.045,2.066), (gold,.032,2.066)))
    _turn(m,0,0,16,(.032,2.621), (
        (gold,.076,2.65), (petrol,.081,2.699), (gold,.055,2.706),
        (teak,.052,2.79), (gold,.075,2.795), (gold,.075,2.808),
        (petrol,.044,2.827), (gold,.031,2.856), (gold,0.,2.863)))



def _spar(m, mat, start, end, half_width, half_height):
    # A hand-softened section along the exposed teak edge.
    a,b = half_width,half_height
    corner = min(.0065, .4*a, .4*b)
    section = [(-a+corner,-b), (a-corner,-b), (a,-b+corner), (a,b-corner),
               (a-corner,b), (-a+corner,b), (-a,b-corner), (-a,-b+corner)]
    first, last = [[f(u,v) for u,v in section] for f in (start,end)]
    m._face(mat,first[::-1])
    m._face(mat,last)
    for k in range(8):
        m.quad(mat, first[k-1],first[k],last[k],last[k-1])


def _cushion(m, chair, coral, cream, petrol):
    # The piping follows the whole volume, including the back and the tucked corners.
    cy = .632+chair[4]
    def p(x,t,h):
        return _back(chair,x,cy+t,h)
    def ring(w, height, bevel, offset):
        a,b = w,height
        d = bevel
        return [p(x,t,offset) for x,t in (
            (-a+d,-b),(a-d,-b),(a-.25*d,-b+.25*d),(a,-b+d),
            (a,b-d),(a-.25*d,b-.25*d),(a-d,b),(-a+d,b),
            (-a+.25*d,b-.25*d),(-a,b-d),(-a,-b+d),(-a+.25*d,-b+.25*d))]
    rings = [ring(*q) for q in (
        (.225,.081,.034,-.012),(.261,.113,.035,.018),(.264,.115,.035,.039),
        (.265,.116,.036,.048),(.255,.109,.04,.074),(.216,.080,.045,.099))]
    m._face(coral,rings[0])
    for k,(a,b) in enumerate(zip(rings,rings[1:])):
        for j in range(len(a)):
            m.quad(cream if k==2 else coral, a[j-1],b[j-1],b[j],a[j])
    for j in range(len(rings[-1])):
        m.tri(coral, rings[-1][j],rings[-1][j-1],p(0,0,.112))
    for side in (-1,1):
        a,b = side*.154-.019, side*.154+.019
        m.quad(petrol,p(a,.1,.036), p(a,.222,.024), p(b,.222,.024),p(b,.1,.036))
        m.quad(petrol,p(a,.222,.024),p(a,.24,-.042),p(b,.24,-.042),p(b,.222,.024))


def _lounger(m, chair, index, teak, gold, petrol, cream, azure, coral):
    def p(u,y,v):
        return _place(chair,u,y,v)
    def back(x,t,h):
        return _back(chair,x,t,h)
    yaw = chair[2]
    # Two outriggers on each side share the same central pivot but pass one
    # another on offset planes. Broad rubber shoes stop them sinking into sand.
    for sign in (-1,1):
        u = SIDE*sign
        _spar(m,teak,lambda x,y:p(u+x,AXIS+y,TOE-.024),
              lambda x,y:p(u+x,AXIS+y,.731),.026,.028)
        _spar(m,teak,lambda x,y:back(u+x,-.011,y),
              lambda x,y:back(u+x,BACK+.017,y),.025,.027)
        for k, (a,b) in enumerate(((-.801,.655),(.655,-.801))):
            x = sign*(.326+.044*k)
            m.box(petrol,p(x,.015,a),(.062,.030,.102),yaw)
            m.beam(teak,p(x,.0265,a),p(x,AXIS-.024,b),.038,.052)
        for z,y,width in ((PIVOT,AXIS,.029),(-.073,.1845,.021)):
            m.beam(gold,p(sign*.301,y,z),p(sign*.398,y,z),.023)
            x = sign*.399
            ring = [p(x,y+width*cos(i*pi/5),z+width*sin(i*pi/5)) for i in range(10)]
            m._face(gold,ring if sign>0 else ring[::-1])
            m.beam(petrol,p(x,.004+y,z-.009),p(x,.004+y,z+.009),.004)
        # Three successive notches, with the stay seated in a different one on each chair.
        for k in range(3):
            m.box(petrol,p(sign*.322,.383,.481+.098*k),(.035,.036,.034),yaw)
        catch = .481+.098*(2 if index==0 else 0)
        m.beam(teak,back(sign*.33,.514,-.026),p(sign*.323,.388,catch-.022),.031,.037)
        m.beam(gold,back(sign*.303,.514,-.023),back(sign*.381,.514,-.023),.021)
        # Cantilevered arms with one shorter cleat behind the hinge.
        x = sign*.386
        for z in (-.292,.144):
            m.beam(petrol,p(x,.39,z),p(x,.56,z-.029),.025)
        _spar(m,teak,lambda a,b:p(x+a,.569+b,-.384),
              lambda a,b:p(x+a,.569+b,.178),.034,.021)
    for z, h in ((TOE, AXIS-.021), (PIVOT,AXIS-.025), (.652,AXIS-.029)):
        m.box(teak,p(0,h,z),(.691,.043,.046),yaw)
    for end, other in ((-.801,.655),(.655,-.801)):
        z = end+(other-end)*(.068-.0265)/(AXIS-.024-.0265)
        m.box(teak,p(0,.068,z),(.721,.036,.033),yaw)
    m.beam(teak,back(-SIDE,BACK,-.021),back(SIDE,BACK,-.021),.04,.046)

    # A continuous tensioned sling. Coloured stripes replace individual panels
    # instead of sitting on top of them. The perimeter is held in the rail slot.
    xs = [-CLOTH,-.304,-.271,-.247,-.232,0,.232,.247,.271,.304,CLOTH]
    for inclined in (False,True):
        def cloth(x,t):
            bow = (1-(x/CLOTH)**2)*sin(pi*t)
            if inclined:
                return back(x,t*BACK,-.024*bow)
            return p(x,AXIS-.038*bow,TOE+(PIVOT-TOE)*t)
        for k in range(4):
            a,b = k/4,(k+1)/4
            for j,(u,v) in enumerate(zip(xs,xs[1:])):
                dye = azure if j in (1,8) else petrol if j in (3,6) else cream
                m.quad(dye,cloth(u,a),cloth(u,b),cloth(v,b),cloth(v,a))
    _cushion(m,chair,coral,cream,petrol)


def _towel(m, chair, cream, azure, coral):
    # Crosswise stripes double around the outer rail and fall under gravity.
    folds = [(.226,.0),(.11,.0),(0,.0),(-.154,.0),(-.298,.0),(-.316,.421),
             (-.36,.428),(-.391,.414),(-.406,.373),(-.413,.268),(-.415,.178),
             (-.415,.149),(-.416,.132),(-.416,.117),(-.415,.089)]
    def fabric(i,t):
        x,y = folds[i]
        z = -.958 + .369*t+.033*x
        wave = sin(t*tau*2.7+.05*x)
        if i<=4:
            bow = (1-(x/CLOTH)**2)*sin(pi*(z-TOE)/(PIVOT-TOE))
            y = AXIS-.038*bow+.014+.003*wave
        elif i>=8:
            x += .015*wave
            y += .012*t
        return _place(chair,x,y,z)
    for i in range(len(folds)-1):
        mat = cream if i in (10,12) else coral if i==11 else azure
        for j in range(10):
            a,b = j/10,(j+1)/10
            m.quad(mat,fabric(i,a),fabric(i+1,a),fabric(i+1,b),fabric(i,b))
    for j in range(13):
        x,y,z = fabric(len(folds)-1,(j+.5)/13)
        m.beam(cream,(x,y,z),(x-.007,y-.042,z+.008*sin(j)),.008)



def _refreshments(m, teak, gold, petrol, cream, azure, coral):
    x,z,y = TABLE_X, TABLE_Z, TABLE_Y
    # A low tripod with a turned teak lip. Its feet stand apart from the parasol ballast.
    for i in range(3):
        a = i*tau/3 + .18
        foot = (x+.181*sin(a),.019,z+.181*cos(a))
        m.cyl(petrol,(foot[0],.011,foot[2]),.023,.022,8)
        m.beam(teak,foot,(x+.106*sin(a),y-.055,z+.106*cos(a)),.03,.035)
        m.beam(petrol,(x,.209,z),(x+.15*sin(a),.21,z+.15*cos(a)),.018)
    _turn(m,x,z,24,(0.,y-.067), (
        (teak,.207,y-.067),(teak,.253,y-.048),(petrol,.257,y-.038),
        (teak,.257,y-.01),(teak,.248,y+.006),(gold,.239,y+.006),
        (cream,.228,y),(cream,0.,y)))
    # Insulated flask with a separate drinking cup and a folded carrying bail.
    x -= .095
    z += .034
    _turn(m,x,z,16,(0.,y),(
        (petrol,.049,y),(petrol,.055,y+.009),(gold,.055,y+.025),
        (coral,.055,y+.199),(coral,.048,y+.216),(gold,.036,y+.221),
        (gold,.036,y+.238),(petrol,.042,y+.242),(petrol,.042,y+.281),
        (gold,.038,y+.286),(gold,0.,y+.286)))
    strap = [(x+u,y+h,z) for u,h in ((-.043,.259),(-.048,.302),(-.033,.317),
                                       (.033,.317),(.048,.302),(.043,.259))]
    for a,b in zip(strap,strap[1:]):
        m.beam(petrol,a,b,.009,.012)
    x,z = TABLE_X+.098,TABLE_Z-.053
    _turn(m,x,z,14,(0.,y),(
        (petrol,.035,y),(azure,.043,y+.009),(azure,.047,y+.083),
        (gold,.047,y+.088),(cream,.04,y+.089),(cream,.04,y+.063),
        (petrol,0.,y+.063)))


def _sandals(m, petrol, coral, gold):
    # Offset the feet, mirror the toe shape and let the straps bridge over each sole.
    half = [(-.042,-.13),(-.004,-.143),(.036,-.129),(.053,-.094),
            (.045,-.035),(.035,.044),(.04,.101),(.029,.128),(.0,.137),
            (-.033,.126),(-.041,.097),(-.037,.044),(-.054,-.057),(-.054,-.105)]
    for s in (-1,1):
        pose = (1.376+s*.089, -1.32+.027*s, -6.4-11*s)
        def p(u,y,v):
            return _place(pose,s*u,y,v)
        sole = [(p(u,0,v)[0],p(u,0,v)[2]) for u,v in half]
        insole = [(p(.915*u,0,.955*v)[0],p(.915*u,0,.955*v)[2]) for u,v in half]
        m.prism(petrol,sole,0.,.015)
        m.prism(coral,insole,.013,.021)
        m.cyl(gold,p(-.005,.035,-.092),.006,.032,7)
        for side in (-1,1):
            m.beam(petrol,p(-.005,.05,-.092),p(.029*side,.067,-.043),.016,.008)
            m.beam(petrol,p(.029*side,.067,-.043),p(.036*side,.017,.024),.017,.008)


def build(m):
    teak = m.mat("Brisa sanded teak", "#cb935a", .57, finish="wood")
    gold = m.mat("Brisa brushed brass", "#c79a5e", .38, .62)
    petrol = m.mat("Brisa deep sea enamel", "#164354", .43, .18, double_sided=True)
    cream = m.mat("Brisa ivory sailcloth", "#fff1cf", .87, double_sided=True)
    azure = m.mat("Brisa azure sailcloth", "#149ab7", .84, double_sided=True)
    coral = m.mat("Brisa coral canvas", "#ea624b", .82, double_sided=True)
    _canopy(m,teak,gold,petrol,cream,azure)
    for i,chair in enumerate(CHAIRS):
        _lounger(m,chair,i,teak,gold,petrol,cream,azure,coral)
    _towel(m,CHAIRS[0],cream,azure,coral)
    _refreshments(m,teak,gold,petrol,cream,azure,coral)
    _sandals(m,petrol,coral,gold)
