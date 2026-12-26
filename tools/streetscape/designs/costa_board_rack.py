"""Costa beach hire. Three cradled singles face the promenade (-Z)."""

from math import cos, dist, radians, sin, tau

from architecture.geometry import cross, normalized, subtract


TITLE = "Стойка проката каяков Costa"
CATEGORY = "Скамьи и отдых"

# From stern to bow: half-breadth, keel rocker, sheer, deck and cockpit.
STATIONS = (
    (-1.840,.012,.225,.309,.315,0),
    (-1.798,.046,.183,.291,.302,0),
    (-1.652,.093,.122,.254,.277,0),
    (-1.410,.161,.063,.220,.252,0),
    (-1.175,.213,.027,.200,.249,0),
    (-.960,.259,.012,.194,.252,0),
    (-.759,.296,.004,.191,.261,0),
    (-.644,.313,.002,.190,.266,0),
    (-.613,.317,.002,.190,.267,.083),
    (-.541,.325,.001,.190,.268,.147),
    (-.417,.333,0,.191,.269,.197),
    (-.254,.341,0,.192,.272,.221),
    (-.078,.343,0,.194,.278,.222),
    ( .106,.338,0,.198,.283,.207),
    ( .268,.330,0,.202,.289,.174),
    ( .398,.321,.001,.205,.294,.124),
    ( .478,.314,.002,.207,.296,.069),
    ( .508,.311,.002,.208,.297,0),
    ( .719,.286,.007,.211,.299,0),
    ( .960,.246,.017,.217,.301,0),
    (1.210,.198,.039,.232,.305,0),
    (1.458,.144,.082,.256,.313,0),
    (1.692,.088,.149,.298,.340,0),
    (1.874,.036,.219,.342,.362,0),
    (1.920,.010,.276,.361,.369,0),
)
# All three boats roll toward the customer. Turn the middle one end for
# end, and step the top shelf back to expose the lower cockpit openings.
CRAFT = ((.353,-.347,1,18), (.945,-.301,-1,22), (1.537,-.250,1,26))
POSTS = (-.96,.96)


def _place(craft, xyz, vector=False):
    height, offset, bow, roll = craft
    x,y,z = xyz
    a = radians(roll)
    return (bow*x, y*cos(a)+bow*z*sin(a)+(0 if vector else height),
            bow*z*cos(a)-y*sin(a)+(0 if vector else offset))


def _section(s, side):
    x, w, low, high, deck, hole = s
    def shell(breadth, level):
        return x,low+level*(high-low),side*w*breadth

    def top(z):
        return x,high+(deck-high)*(1-(z/w)**2),side*z

    return [shell(0,0),shell(.46,.104),shell(.78,.32),shell(.94,.615),
            shell(.995,.87),shell(1,.954),shell(.979,1),top(.82*w+hole*.18),
            top(.46*w+hole*.54),top(hole)]


def _depth(x, z):
    """Height of deck fittings along the cambered foredeck."""
    for p,q in zip(STATIONS,STATIONS[1:]):
        if p[0] <= x <= q[0]:
            t = (x-p[0])/(q[0]-p[0])
            w,high,deck = (p[i]+t*(q[i]-p[i]) for i in (1,3,4))
            return high+(deck-high)*(1-(z/w)**2)
    raise ValueError(x)


def _tube(m, mat, path, r, count=6, closed=False):
    """Parallel transport the section around the grip, lashing or rope."""
    across = (0,0,1)
    rings = []
    for i, p in enumerate(path):
        a = path[i-1] if i or closed else p
        b = path[(i+1)%len(path)] if i+1<len(path) or closed else p
        along = normalized(subtract(b,a))
        if abs(sum(x*y for x,y in zip(across,along))) > .96:
            across = (0,1,0) if abs(along[1])<.9 else (1,0,0)
        side = normalized(cross(along,across))
        across = cross(side,along)
        normals = [tuple(x*cos(tau*j/count)+y*sin(tau*j/count) for x,y in zip(across,side))
                   for j in range(count)]
        ring = [tuple(x+r*n for x,n in zip(p,normal)) for normal in normals]
        rings.append((ring,normals))
    if closed:
        rings.append(rings[0])
    else:
        m._face(mat,rings[0][0][::-1])
        m._face(mat,rings[-1][0])
    for (a,na),(b,nb) in zip(rings,rings[1:]):
        for j in range(count):
            m._face(mat,(a[j-1],a[j],b[j],b[j-1]),normals=(na[j-1],na[j],nb[j],nb[j-1]))


def _kayak(m, craft, body, trim, seam, lining, rubber, steel, rope):
    def p(*xyz):
        return _place(craft,xyz)

    def seat_piece(mat, a, b, span, thickness):
        # A seat banked on the stand still spans the cockpit across the
        # boat's own transverse axis, even at the near-vertical backrest.
        center = p(*((u+v)/2 for u,v in zip(a,b)))
        along = normalized(subtract(b,a))
        right = (0,0,-1)
        axes = tuple(_place(craft,v,True) for v in (right,cross(along,right),along))
        m._block(mat,center,(span,thickness,dist(a,b)),axes)

    # Symmetric hull halves share a fine keel and a softly rounded chine.
    # The upper strakes stop at the coaming, leaving a true opening.
    strips = {}
    for side in (-1,1):
        strips[side] = rows = [_section(s,side) for s in STATIONS]
        normals = []
        for i,row in enumerate(rows):
            left, right = rows[max(i-1,0)], rows[min(i+1,len(rows)-1)]
            n = []
            for j,point in enumerate(row):
                tangent = subtract(right[j], left[j])
                if j == 0:
                    across = (0,0,side)
                elif j == len(row)-1:
                    _,w,_,high,deck,hole = STATIONS[i]
                    across = (0,2*(deck-high)*hole/w**2,-side)
                else:
                    across = subtract(row[j+1],row[j-1])
                direction = normalized(cross(tangent,across) if side>0 else cross(across,tangent))
                n.append(_place(craft,direction,True))
            normals.append(n)
        for i,(a,b) in enumerate(zip(rows,rows[1:])):
            for j in range(len(a)-1):
                mat = seam if j == 4 else trim if j == 3 else body
                if i in (0,23):
                    mat = rubber
                elif i == 22 and j >= 5:
                    mat = trim
                ring = [(i,j),(i+1,j),(i+1,j+1),(i,j+1)]
                if side<0:
                    ring.reverse()
                m._face(mat, [p(*rows[r][k]) for r,k in ring],
                        normals=[normals[r][k] for r,k in ring])
    for i in (0,-1):
        cap = strips[1][i] + strips[-1][i][-2:0:-1]
        m._face(rubber,[p(*v) for v in (cap if i == 0 else cap[::-1])])

    opening = [row[-1] for row in strips[1][7:18]] + [row[-1] for row in strips[-1][16:7:-1]]
    last = [p(*v) for v in opening]
    for mat,scale,rise in ((body,.996,.029),(seam,1.022,.038),(rubber,1.017,.054),
                           (rubber,.897,.052),(lining,.865,.006),(lining,.728,None)):
        ring = [p((x+.07)*scale-.07, y+rise if rise is not None else .064, z*scale)
                for x,y,z in opening]
        for j in range(len(last)):
            m.quad(mat,last[j-1],last[j],ring[j],ring[j-1])
        last = ring
    m._face(rubber,last)

    # Bucket seat, angled padded back and paired adjustable foot pegs.
    for sign in (-1,1):
        m.beam(lining,p(.067,.093,sign*.096),p(.317,.115,sign*.078),.031)
        m.beam(rubber,p(.267,.139,sign*.065),p(.316,.185,sign*.118),.069)
    for a,b in ((-.409,-.11),(-.114,.011)):
        seat_piece(lining,(a,.092,0),(b,.102,0),.266,.072)
    for a,b in (((-.39,.096),(-.438,.277)), ((-.438,.277),(-.483,.381))):
        seat_piece(rubber,(*a,0),(*b,0),.294,.047)
    m.beam(lining,p(-.476,.352,-.143),p(-.476,.352,.143),.062,.087)
    m.beam(trim,p(-.469,.351,-.084),p(-.469,.351,.084),.066,.022)

    # Watertight stern hatch. Its rim and lid rise from the same deck camber.
    rings = []
    for r, lift in ((.153,-.003),(.145,.019),(.127,.024),(.115,.021)):
        ring=[]
        for i in range(14):
            x,z = -1.076 + 1.16*r*cos(tau*i/14),r*sin(tau*i/14)
            ring.append(p(x,_depth(x,z)+lift,z))
        rings.append(ring)
    for (a,b), mat in zip(zip(rings,rings[1:]),(rubber,steel,rubber)):
        for i in range(14):
            m.quad(mat,a[i-1],b[i-1],b[i],a[i])
    center = p(-1.076,_depth(-1.076,0)+.025,0)
    bottom = p(-1.076,_depth(-1.076,0)-.027,0)
    for i in range(14):
        m.tri(lining,center,rings[-1][i],rings[-1][i-1])
        m.tri(rubber,bottom,rings[0][i-1],rings[0][i])
    m.beam(rubber,p(-1.151,.281,0),p(-1.00,.281,0),.034,.022)

    # The crossed elastic follows the convex foredeck through the centre
    # fairleads. Each end carries a contrasting soft grab loop.
    for sign in (-1,1):
        clips=[]
        for x,z in ((.727,.171*sign),(.975,-.138*sign),(1.208,.103*sign),(1.403,-.080*sign)):
            h = _depth(x,z)
            m.beam(seam,p(x-.026,h+.003,z),p(x+.026,h+.003,z),.033,.032)
            if clips:
                a = clips[-1]
                x_mid = (a[0]+x)*.5
                peak = p(x_mid,_depth(x_mid,0)+.015+sign*.004,0)
                m.beam(rubber,p(*a),peak,.012)
                m.beam(rubber,peak,p(x,h+.013,z),.012)
            clips.append((x,h+.013,z))
    for x,dx in ((-1.727,-.077),(1.79,.070)):
        loop=[]
        for sz,k in ((-1,-1),(-1,1),(1,1),(1,-1)):
            u, v = x+k*dx, sz*(.044 if k<0 else .058)
            loop.append(p(u,_depth(x-dx,.045)+(.006 if k<0 else .084),v))
        _tube(m,rope,loop,.011,5)
        _tube(m,rubber,loop[1:3],.019,7)


def _cradle(m, craft, x, timber, pad, enamel, metal):
    y, _, bow, _ = craft
    station = next(row for row in STATIONS if row[0] == x*bow)
    port, starboard = _section(station,-bow), _section(station,bow)
    curve = [_place(craft,p) for p in (port[2],port[1],port[0],starboard[1],starboard[2])]

    def saddle(mat, bottom, top, half):
        def edge(p,sign):
            return x+sign*half,p[1],p[2]

        for a,b,c,d in zip(top,top[1:],bottom,bottom[1:]):
            m.quad(mat,edge(a,-1),edge(b,-1),edge(b,1),edge(a,1))
            m.quad(mat,edge(c,1),edge(d,1),edge(d,-1),edge(c,-1))
            m.quad(mat,edge(c,1),edge(a,1),edge(b,1),edge(d,1))
            m.quad(mat,edge(c,-1),edge(d,-1),edge(b,-1),edge(a,-1))
        m.quad(mat,edge(bottom[0],-1),edge(top[0],-1),edge(top[0],1),edge(bottom[0],1))
        m.quad(mat,edge(bottom[-1],1),edge(top[-1],1),edge(top[-1],-1),edge(bottom[-1],-1))

    middle = [(x,h-.024,z) for _,h,z in curve]
    saddle(timber,[(x,y-.109,z) for _,_,z in curve],middle,.061)
    saddle(pad,middle,[(x,h+.003,z) for _,h,z in curve],.067)
    m.box(timber,(x,y-.153,-.280),(.117,.097,.970))
    m.box(enamel,(x,y-.153,-.737),(.124,.107,.079))
    m.box(metal,(x,y-.15,.088),(.14,.126,.055))
    m.box(enamel,(x,y-.109,-.673),(.081,.171,.066))
    m.box(pad,(x,y-.043,-.673),(.099,.088,.079))
    # A webbing tie over the shoulder and a stainless cam at the street edge.
    path = [(x,y-.143,-.683)]
    for p in (port[5],port[7],port[9],starboard[7],starboard[5]):
        U,V,W = _place(craft,(p[0],p[1]+.014,p[2]))
        path.append((U,V,W))
    path.append((x,y-.140,.064))
    for a,b in zip(path,path[1:]):
        m.beam(enamel,a,b,.032,.011)
    m.box(metal,(x,y-.106,-.705),(.054,.055,.026))


def _frame(m, timber, dark, enamel, pad, metal, stripe):
    for x in POSTS:
        m.box(timber,(x,.074,0),(.174,.132,1.598))
        for s in (-1,1):
            m.box(enamel,(x,.072,.732*s),(.202,.144,.171))
            m.box(metal,(x,.135,.692*s),(.215,.023,.058))
        m.box(timber,(x,1.082,.175),(.135,1.913,.133))
        m.box(enamel,(x,.245,.175),(.156,.237,.152))
        m.box(enamel,(x,2.033,.175),(.172,.092,.183))
        m.box(metal,(x,2.088,.175),(.183,.034,.189))
        m.beam(dark,(x,.130,.679),(x,1.657,.207),.088,.103)
        for h in (.245,.824,1.420,1.987):
            for sign in (-1,1):
                m.box(metal,(x+sign*.077,h,.152),(.018,.032,.034))
        for craft in CRAFT:
            _cradle(m,craft,x,timber,pad,enamel,metal)
    # Sockets join the two stands at the rear without a solid panel.
    for h in (.241,1.128,2.008):
        m.box(dark,(0,h,.266),(2.286,.104,.087))
        m.box(timber,(0,h+.016,.282),(2.338,.093,.062))
    for side in (-1,1):
        m.beam(dark,(side*.943,.335,.245),(side*.395,1.071,.271),.056,.077)
        m.box(stripe,(side*.832,2.012,.219),(.066,.121,.181))
    m.box(enamel,(0,2.023,.166),(.892,.181,.118))
    m.box(metal,(0,2.107,.145),(.922,.016,.105))
    m.sign("C O S T A",(0,2.027,.104),.674,.111,color="#fff0cc")


def _paddle(m, side, color, stripe, shaft, rubber, steel, wood):
    # Both shafts lean away from the crown. Each feathered blade has a
    # convex rib and tapers into the neck instead of ending in a flat disk.
    def p(u,v,d=0):
        return side*(.956+.346*v)+.938*u, .144+.938*v-.346*u*side, .38+d

    _tube(m,shaft,[p(0,.381),p(0,1.732)],.016,8)
    for t in (.478,1.635):
        _tube(m,rubber,[p(0,t),p(0,t+.025)],.041,8)
    for t in (.691,1.283):
        _tube(m,rubber,[p(0,t),p(0,t+.156)],.020,7)
    for t in (.989,1.084):
        _tube(m,steel,[p(0,t),p(0,t+.034)],.020,7)
    for end in (-1,1):
        # Left and right halves fold around the spine to form a shallow cup.
        rows = []
        for t,offset,span in ((0,0,.022),(.065,.004,.046),(.203,.023,.081),
                              (.337,.031,.099),(.399,.031,.092),(.441,.014,.053),(.448,0,.018)):
            row = []
            for u,depth in ((-span,.002),(0,-.028),(span,.001),(0,.012)):
                row.append(p(end*(offset+u),1.055+end*(.607+t),depth))
            rows.append(row)
        for j,(a,b) in enumerate(zip(rows,rows[1:])):
            for i in range(4):
                mat = stripe if j==3 else color
                m.tri(mat,a[i-1],b[i-1],b[i])
                m.tri(mat,a[i-1],b[i],a[i])
        m._face(shaft,rows[0])
        m._face(stripe,rows[-1][::-1])
    peg = p(0,.999)
    m.box(wood,(side*1.153,peg[1],.273),(.476,.082,.089))
    m.box(steel,(peg[0],peg[1],.347),(.073,.086,.117))
    m.box(rubber,(peg[0],peg[1],.411),(.106,.061,.02))


def _vest(m, x, fabric, stripe, webbing, steel, wood):
    # A shoulder hanger bears on the upper fork. A second layer of foam
    # stops either side of the centre zipper and leaves armholes at the top.
    m.box(wood,(x,1.386,-.796),(.052,.056,.139))
    _tube(m,steel,[(x-.029,1.383,-.845),(x-.027,1.417,-.844),
                   (x+.014,1.424,-.844),(x+.028,1.387,-.844),(x,1.334,-.84)],.009,6)
    for s in (-1,1):
        m.beam(wood,(x,1.34,-.844),(x+s*.183,1.284,-.844),.027,.023)
    back = [(-.207,.826),(.207,.826),(.224,.998),(.164,1.127),(.183,1.284),(.102,1.318),
            (.041,1.239),(-.041,1.239),(-.102,1.318),(-.183,1.284),(-.164,1.127),(-.224,.998)]
    m.profile(webbing,[(x+dx,y) for dx,y in back],-.856,-.799)
    for s in (-1,1):
        panel = [(x+s*u,y) for u,y in ((.015,.818),(.199,.823),(.215,.872),(.218,1.032),
                 (.161,1.12),(.183,1.29),(.098,1.33),(.073,1.195),(.014,1.088))]
        m.profile(fabric,panel,-.906,-.84)
        m.box(stripe,(x+s*.126,1.233,-.909),(.088,.063,.012))
        m.box(stripe,(x+s*.109,1.065,-.91),(.125,.021,.012))
        m.box(webbing,(x+s*.151,1.165,-.907),(.031,.065,.016))
    m.box(steel,(x,.961,-.873),(.039,.263,.043))
    for h in (.867,1.002):
        m.box(webbing,(x,h,-.915),(.432,.039,.022))
        m.box(steel,(x-.02,h,-.932),(.092,.055,.021))
        m.box(webbing,(x-.02,h,-.946),(.056,.026,.014))
    m.box(steel,(x,1.071,-.908),(.019,.056,.026))


def _coil(m, x, line, steel, blue):
    m.box(steel,(x,1.392,-.813),(.057,.053,.141))
    m.box(blue,(x,1.401,-.886),(.081,.086,.036))
    for j in range(3):
        path = []
        for i in range(16):
            t = tau*i/16.0
            x0 = (.146-.011*j)*sin(t)*(1-.212*cos(t))
            path.append((x+x0+.014*j,1.172+(.267-.011*j)*cos(t),
                         -.807-.027*j+.007*sin(2*t+j)))
        _tube(m,line,path,.015,5,True)
    _tube(m,line,[(x-.073,1.382,-.851),(x-.193,1.305,-.824),
                  (x-.225,1.14,-.793),(x-.132,.793,-.796),(x-.133,.704,-.805)],.015,5)
    m.box(blue,(x-.133,.719,-.802),(.038,.062,.041))


def _collision():
    # Match the pitching ends instead of blocking the empty space around
    # the stems. A shell's visible side recedes as its deck rolls forward.
    boxes=[]
    for y,z,bow,roll in CRAFT:
        for x,w,depth,bottom,top,axis in ((0,1.578,.665,-.052,.399,.172),
                                         (-1.045,.526,.496,.000,.290,.183),
                                         (1.045,.526,.481,.000,.318,.200),
                                         (-1.450,.310,.313,.045,.287,.221),
                                         (1.450,.310,.303,.055,.326,.239),
                                         (-1.720,.238,.149,.124,.338,.277),
                                         (1.759,.319,.143,.141,.373,.311)):
            shift = -axis*sin(radians(roll))
            boxes.append(((x*bow,y+(top+bottom)/2,z+shift),
                          (w,top-bottom,depth*cos(radians(roll))),0))
    for x in POSTS:
        boxes.extend([((x,.074,0),(.191,.148,1.62),0), ((x,1.097,.175),(.152,1.942,.147),0)])
        for k in range(3):
            t = (k+.5)/3
            boxes.append(((x,.13+1.527*t,.679-.472*t),(.105,.568,.234),0))
        for y,_,_,_ in CRAFT:
            boxes.append(((x,y-.099,-.283),(.128,.210,.974),0))
        side = 1 if x>0 else -1
        for t in (.23,.66,1.09,1.52,1.912):
            width = .243 if t<.4 or t>1.8 else .176
            boxes.append(((side*(.956+.346*t),.144+.938*t,.38),(width,.413,.061),0))
    boxes.extend([((0,.241,.266),(2.302,.122,.11),0),
                  ((0,1.116,.271),(2.768,.144,.139),0),
                  ((0,2.011,.218),(2.302,.124,.199),0),
                  ((-.96,1.117,-.869),(.432,.598,.155),0),
                  ((.946,1.087,-.833),(.338,.700,.113),0),
                  ((0,2.022,.164),(.922,.187,.119),0)])
    return boxes


COLLIDERS = _collision()


def build(m):
    timber = m.mat("Costa honey cedar", "#d39153", .69, finish="wood")
    dark = m.mat("Costa smoked cedar", "#985c39", .73, finish="wood")
    blue = m.mat("Costa maritime enamel", "#164e57", .38, .20)
    metal = m.mat("Costa satin stainless", "#c5cecb", .32, .67)
    pad = m.mat("Costa neoprene", "#23333c", .83)
    lining = m.mat("Costa seat foam", "#536978", .82)
    rope = m.mat("Costa braided flax", "#e4c28d", .79)
    yellow = m.mat("Costa sun polyethylene", "#ffb916", .39)
    coral = m.mat("Costa coral polyethylene", "#f4583e", .38)
    aqua = m.mat("Costa lagoon polyethylene", "#10bab7", .37)
    stripe = m.mat("Costa shell stripe", "#fff1cf", .47)
    orange = m.mat("Costa flotation canvas", "#f6782c", .79)
    for craft,mat in zip(CRAFT,(aqua,coral,yellow)):
        _kayak(m,craft,mat,stripe,blue,lining,pad,metal,rope)
    _frame(m,timber,dark,blue,pad,metal,stripe)
    for side,color in ((-1,yellow),(1,coral)):
        _paddle(m,side,color,stripe,blue,pad,metal,timber)
    _vest(m,POSTS[0],orange,stripe,pad,metal,timber)
    _coil(m,POSTS[1],rope,metal,blue)
