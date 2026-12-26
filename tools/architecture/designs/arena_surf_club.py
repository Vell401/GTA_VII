"""Arena Surf Club, a walk-through beach concession on the eastern Sol promenade.

A folded copper roof drains into a single sand-side scupper. One shaded bay
opens straight to the beach. The counter, rented boards and waiting seats
have their own bays. The front pavement is -Z and the water is +Z.
"""
from math import ceil, cos, sin, tau, sqrt
from architecture.designs.poppy_surf import _across, _board, _upright


TITLE = "Прокат Arena Surf Club"
CATEGORY = "Магазин"
DECK = .088
LAMPS = (
    ("Hire counter", .11, 2.61, -1.02, 1.28),
    ("Boards", 3.32, 2.86, -2.05, 1.14),
    ("Beach passage", -2.35, 2.56, 1.19, .98),
)
LIGHTS = [
    ({"name": "Arena " + name, "translation": (x, y-.042, z), "rotation": (-sqrt(.5), 0, 0, sqrt(.5))},
     {"type": "spot", "color": (1.0, .736, .45), "intensity": energy, "range": 6.0,
      "spot": {"innerConeAngle": .49, "outerConeAngle": 1.12}})
    for name, x, y, z, energy in LAMPS
]


def _eave(x):
    return 3.61 + (.215 * (-.68-x) if x < -.68 else .158 * (x+.68))


def _rim(m, mat, x, y, z, radius, thickness, depth, n=40):
    """Segmented raised enamel ring in a vertical face."""
    def p(i, r, d):
        a = i*tau/n
        return x+r*cos(a), y+r*sin(a), z+d
    for i in range(n):
        low, high = radius-thickness, radius
        m.quad(mat, p(i,low,0), p(i+1,low,0), p(i+1,high,0), p(i,high,0))
        m.quad(mat, p(i,high,0), p(i+1,high,0), p(i+1,high,depth), p(i,high,depth))
        m.quad(mat, p(i,low,0), p(i,low,depth), p(i+1,low,depth), p(i+1,low,0))


def _roundel(m, x, y, z, navy, foam, sea, mango, coral):
    # Three raised breakers against the setting sun. The ridge on the crest
    # continues onto the fascia as a thin turquoise pinstripe.
    def disc(mat, cx, cy, r, d, h):
        m.profile(mat, [(cx+r*cos(tau*i/40), cy+r*sin(tau*i/40)) for i in range(40)], z+d, z+d+h)
    disc(navy, x, y, .638, 0, .134)
    _rim(m, foam, x, y, z-.026, .62, .035, .031)
    disc(mango, x, y+.14, .286, -.021, .023)
    for i in range(9):
        a = .24 + i*.333
        def spoke(r):
            return x+r*cos(a), y+.11+r*sin(a), z-.018
        m.beam(coral if i%2 else mango, spoke(.332), spoke(.417), .026, .018)
    for j, (mat, w, h) in enumerate(((foam, .515, -.049), (sea, .48, -.195), (coral, .34, -.342))):
        line = [(x+u*w/12, y+h-.055*sin(u*.32)) for u in range(-12,13)]
        ribbon = line + [(a,b-.087) for a,b in reversed(line)]
        m.profile(mat, ribbon, z-.052-j*.003, z-.023)


def _chair(m, x, z, heading, frame, cloth, edge, wood):
    """Folding sling chair. Feet touch the veranda and the open X is pinned."""
    c,s = cos(heading),sin(heading)
    def p(u,v,d):
        return x+u*c+d*s, DECK+v, z-u*s+d*c
    for sign in (-1,1):
        m.beam(frame, p(.306*sign,.016,-.301), p(.306*sign,.56,.178), .035)
        m.beam(frame, p(.294*sign,.016,.328), p(.294*sign,.45,-.293), .034)
        m.beam(frame, p(.31*sign,.265,.12), p(.31*sign,.897,.354), .033)
        m.beam(wood, p(.31*sign,.565,-.195), p(.31*sign,.574,.25), .065, .038)
        m.beam(frame, p(.31*sign,.41,-.184), p(.31*sign,.565,-.194), .03)
        m.beam(edge, p(.284*sign,.302,-.054), p(.34*sign,.302,-.054), .05)
    for v,d in ((.425,-.257),(.388,.18),(.869,.348)):
        m.beam(frame,p(-.31,v,d),p(.31,v,d),.035)
    for i in range(7):
        u = -.273+i*.078
        mat = cloth if i%2==0 else edge
        m.beam(mat,p(u+.039,.437,-.27),p(u+.039,.377,.183),.077,.026)
        m.beam(mat,p(u+.039,.381,.165),p(u+.039,.874,.348),.077,.028)


def build(m):
    sand = m.mat("Arena salt aggregate", "#d0b998", .83, finish="concrete")
    shell = m.mat("Arena lime plaster", "#f7e9c9", .78, finish="plaster")
    cedar = m.mat("Arena cedar grain", "#c4844e", .67, finish="wood")
    teak = m.mat("Arena sunwashed teak", "#dfa870", .71, finish="wood")
    redwood = m.mat("Arena dark oiled wood", "#875036", .62, finish="wood")
    aqua = m.mat("Arena lagoon siding", "#25a9a7", .63, finish="wood")
    teal = m.mat("Arena glazed teal", "#177876", .40, .12)
    navy = m.mat("Arena marine enamel", "#173e50", .42, .26)
    oxide = m.mat("Arena blue copper standing seam", "#4b888b", .55, .28)
    bronze = m.mat("Arena satin bronze", "#c88b48", .36, .58)
    metal = m.mat("Arena polished tubes", "#bdcaca", .29, .75)
    foam = m.mat("Arena ivory powder coat", "#fff1cc", .49)
    mango = m.mat("Arena citrus yellow", "#ffc251", .38, .08)
    coral = m.mat("Arena hot coral", "#ed5b43", .43)
    orange = m.mat("Arena tangerine awning", "#f47b3a", .66)
    wine = m.mat("Arena woven red piping", "#b93438", .64)
    mint = m.mat("Arena mint polyester", "#7ee3ca", .29, .11)
    blue = m.mat("Arena marine resin", "#3676b7", .26, .07)
    rose = m.mat("Arena sunset polyester", "#dd4380", .33, .09)
    glass = m.mat("Arena pale shop glass", "#9fdadb", .15, .12, alpha=.19)
    transom = m.mat("Arena ribbed bottle glass", "#73b4b8", .25, .16, emission=.095)
    lamp = m.mat("Arena opal shade", "#ffe4a8", .27, emission=.95)
    ivory = m.mat("Arena lettering edge", "#fff4d4", .36, emission=.33)

    # One uninterrupted structural profile from ramp toe to ramp toe through
    # the public aisle. There are no upright end faces at either grade break.
    substrate = DECK - .007
    _across(m,sand,-3.38,-1.34,[(-4.085,0),(4.015,0),(4.015,.009),
                                (3.58,substrate),(-3.69,substrate),(-4.085,.009)])
    _across(m,sand,-1.34,1.32,[(-4.085,0),(3.58,0),(3.58,substrate),
                               (-3.69,substrate),(-4.085,.009)])
    m.prism(sand,[(-5.47,-3.39),(-5.17,-3.69),(-3.38,-3.69),(-3.38,3.58),
                  (-5.21,3.58),(-5.47,3.32)],0,substrate)
    m.prism(sand,[(1.32,-3.69),(5.15,-3.69),(5.46,-3.38),(5.46,3.33),
                  (5.21,3.58),(1.32,3.58)],0,substrate)

    # Independent finish materials keep the thin lamellae out of the solid
    # collision mesh. UVs follow world metres across the sub-metre segments.
    deck_teak = m.mat("Arena deck pale teak","#dfa870",.71,finish="wood")
    deck_cedar = m.mat("Arena deck cedar","#c4844e",.67,finish="wood")
    deck_rim = m.mat("Arena deck oiled trim","#875036",.62,finish="wood")
    inlay = m.mat("Arena deck bronze line","#c88b48",.36,.58)
    def slat(mat,a,b,z,depth,along_z=False):
        pieces = ceil((b-a)/.90)
        stride = (b-a)/pieces
        for i in range(pieces):
            x = a+(i+.5)*stride
            center = (z,DECK-.0035,x) if along_z else (x,DECK-.0035,z)
            size = (depth,.007,stride) if along_z else (stride,.007,depth)
            m.box(mat,center,size)

    front_sill, rear_sill = -3.607, 3.487
    half_sill = .0675
    course = (rear_sill-front_sill-2*half_sill)/40
    for i in range(40):
        z=front_sill+half_sill+(i+.5)*course
        end=5.342 if i not in (0,39) else 5.19
        join = -.3 + (i%4-1.5)*1.48
        for j,(a,b) in enumerate(((-end,join),(join,end))):
            slat((deck_teak,deck_cedar,deck_teak,deck_teak,deck_cedar)[(i*2+j)%5],
                 a+.003,b-.003,z,course-.005)
    for sign in (-1,1):
        x=5.401*sign
        slat(deck_rim,-3.33,3.30,x-.0335,.049,True)
        slat(deck_rim,-3.33,3.30,x+.0335,.049,True)
        slat(inlay,-3.33,3.30,x,.018,True)
    # The bronze is let into the sill, sharing the top plane and both edges.
    # A thin box on top gives a capsule two opposing contact normals at the lip.
    for z in (front_sill, rear_sill):
        edge0, edge1 = z-half_sill, z+half_sill
        for mat, a, b in ((deck_rim,edge0,z-.0105), (inlay,z-.0105,z+.0105),
                          (deck_rim,z+.0105,edge1)):
            slat(mat,-5.16,5.16,(a+b)*.5,b-a)

    # Roof folded around a visible valley. Underside ribs, solid webs and returns
    # meet the timber columns at both ends. The rear wing also shields the lockers.
    for left,right in ((-5.73,-.68),(-.68,5.73)):
        def leaf(mat, z, Z, bottom, top):
            m.profile(mat,[(left,_eave(left)+bottom),(right,_eave(right)+bottom),
                           (right,_eave(right)+top),(left,_eave(left)+top)], z, Z)
        leaf(cedar,-2.62,3.665,-.105,0)
        leaf(oxide,-2.665,3.702,0,.094)
        for z in (-2.67,3.64):
            leaf(navy,z,z+.083,-.207,.083)
            leaf(foam,z-.013,z+.10,.049,.107)
        for j in range(1,11):
            x=left+(right-left)*j/11
            m.box(teal,(x,_eave(x)+.117,.51),(.033,.048,6.31))
        for z in (-2.20,-.35,1.30,3.05):
            leaf(redwood,z-.085,z+.085,-.285,-.092)
        for j in range(10):
            x=left+(j+.50)*(right-left)/10
            m.box(teak,(x,_eave(x)-.122,.523),(.059,.058,6.113))
    for x in (-5.695,5.695):
        m.box(foam,(x,_eave(x)-.04,.52),(.095,.245,6.30))
    m.box(navy,(-.68,3.714,.526),(.18,.042,6.392))
    for s in (-1,1):
        m.box(bronze,(-.68+.107*s,3.737,.546),(.032,.068,6.32))
    m.box(teal,(-.68,3.623,3.735),(.31,.185,.268))
    m.cyl(oxide,(-.68,1.924,3.758),.065,3.293,12)
    for y in (.31,1.25,2.95):
        m.cyl(bronze,(-.68,y,3.758),.076,.042,12)
        m.beam(navy,(-.68,y,3.74),(-.68,y,3.03),.05)
    m.beam(oxide,(-.68,.289,3.758),(-.68,.15,3.914),.127)
    for x in (-5.11,5.11):
        for z in (-2.2,3.05):
            top=_eave(x)-.266
            m.box(cedar,(x,(top+DECK)/2,z),(.164,top-DECK,.167))
            m.box(teal,(x,.285,z),(.218,.395,.22))
            for y in (.46,top-.084):
                m.box(bronze,(x,y,z),(.201,.055,.206))
            tx=x-(.73 if x>0 else -.73)
            m.beam(teak,(x,top-1.03,z),(tx,_eave(tx)-.273,z),.106,.108)
            m.beam(cedar,(x,top-.82,z),(x,top,z+(.83 if z<0 else -.83)),.108,.104)
        m.box(redwood,(x,_eave(x)-.31,.418),(.145,.147,5.71))


    # A two-bay hut set back into the veranda. Left bay is the public cut-through.
    x0,x1=-3.48,3.54
    front,back=-.35,3.03
    m.box(shell,(.02,1.49,back),(2.83,2.81,.16))
    m.box(teal,(2.43,1.49,back),(2.16,2.81,.16))
    for x,w in ((-3.367,.245),(-1.372,.238)):
        for z in (front,back):
            m.box(navy,(x,1.511,z),(w,2.85,.238))
            m.box(teak,(x,1.517,z-.133 if z<0 else z+.133),(.146,2.86,.043))
    for z in (front,back):
        m.box(teal,(-2.37,2.627,z),(1.83,.394,.174))
        for y in (2.426,2.82):
            m.box(cedar,(-2.37,y,z),(1.88,.085,.23))
    m.sign("BEACH",(-2.37,2.626,front-.099),1.25,.211)
    m.sign("RENTALS",(-2.37,2.622,back+.099),1.37,.209,180)

    # Window cuts stay open through the full wall thickness. Segmented siding
    # continues onto the returns and onto the ventilated service wall.
    def side(x, a, b, low, high, hand):
        m.box(teal,(x,(low+high)*.5,(a+b)*.5),(.142,high-low,b-a))
        n=max(1,round((high-low)/.172))
        d=(high-low)/n
        for j in range(n):
            col=(aqua,aqua,teal,aqua,aqua,aqua)[j%6]
            m.box(col,(x+hand*.084,low+(j+.5)*d,(a+b)/2),(.038,d-.008,b-a))
    for hand,x in ((-1,x0),(1,x1)):
        lo=.91 if hand<0 else 1.18
        side(x,front,.18,DECK,2.876,hand)
        side(x,2.56,back,DECK,2.876,hand)
        side(x,.18,2.56,DECK,lo,hand)
        side(x,.18,2.56,2.372,2.876,hand)
        for z in (.18,1.365,2.56):
            m.box(foam,(x,1.635,z),(.23,1.55,.073))
        for y in (lo,2.376):
            m.box(cedar,(x,y,1.37),(.29,.094,2.52))
        m.box(redwood,(x,2.861,1.34),(.21,.14,3.73))
        for a,b in ((.19,1.35),(1.38,2.55)):
            # One physical pane per light, its outer glazing beads proud of the wall.
            m.quad(glass,(x,lo,a),(x,2.367,a),(x,2.367,b),(x,lo,b))
        for j in range(7):
            z=.22+j*.381
            m.beam(teak,(x+hand*.085,2.519,z),(x+hand*.42,2.401,z),.052,.065)
        m.box(foam,(x+hand*.326,2.391,1.345),(.24,.062,2.63))
        for z in (front+.038,back-.045):
            m.box(foam,(x+hand*.105,1.51,z),(.104,2.85,.11))

    # Ribbed clerestory fills the irregular space between the two soffits.
    for z in (front,back):
        m.box(navy,(.04,2.916,z),(7.32,.154,.212))
        m.box(teak,(.04,2.833,z),(7.32,.095,.191))
        for a,b,n in ((x0,-.68,5),(-.68,x1,8)):
            for j in range(n):
                left=a+j*(b-a)/n
                right=left+(b-a)/n
                m.profile(transom if j%3!=1 else teal,
                          [(left,2.969),(right,2.969),(right,_eave(right)-.251),(left,_eave(left)-.251)],
                          z-.056,z+.056)
                u=_eave(left)-.196
                m.box(cedar,(left,(u+2.95)/2,z),(.061,u-2.95,.143))
        for x in (x0,x1):
            m.box(cedar,(x,(2.95+_eave(x)-.27)/2,z),(.117,_eave(x)-3.22,.203))
    for x in (x0,x1):
        m.box(aqua,(x,(2.899+_eave(x)-.1)/2,1.36),(.142,_eave(x)-2.999,3.36))
        for j in range(8):
            m.box(cedar,(x,(2.899+_eave(x)-.21)/2,-.26+j*.456),
                  (.198,_eave(x)-3.109,.068))

    # Customer-facing counter and lifted shutter. Woven timber slats, toe kick,
    # an inset payment terminal and a row of wax tins make the post visibly staffed.
    m.box(navy,(.167,.174,-.61),(2.9,.172,.84))
    m.box(teal,(.167,.638,-.61),(2.973,.79,.96))
    for j in range(25):
        x=-1.263+j*.119
        m.box(cedar if j%4 else teak,(x,.641,-1.122),(.097,.748,.073))
    for y in (.238,.992):
        m.box(bronze,(.167,y,-1.158),(3.027,.049,.043))
    counter=[(-1.399,-1.279),(-1.298,-1.382),(1.579,-1.382),(1.704,-1.257),(1.704,-.012),(-1.399,-.012)]
    m.prism(foam,counter,1.01,1.106)
    m.box(redwood,(.13,1.06,-1.391),(2.866,.084,.037))
    m.box(teal,(.167,.646,-1.176),(1.639,.393,.065))
    m.sign("BOARD HIRE",(.167,.646,-1.216),1.438,.232)
    for x in (-1.298,1.583):
        m.box(navy,(x,1.953,front),(.172,1.708,.201))
        m.box(metal,(x,1.94,front-.109),(.061,1.655,.028))
    m.box(navy,(.16,2.688,front),(2.977,.325,.215))
    for j in range(4):
        m.box(aqua,(.139,2.52+j*.081,front-.133),(2.761,.073,.043))
    m.box(redwood,(.14,2.462,-.706),(3.15,.095,.84))
    m.box(foam,(.14,2.436,-1.122),(3.153,.103,.059))
    for x in (-1.24,1.48):
        m.beam(bronze,(x,2.815,front-.112),(x,2.441,-1.072),.03)
    m.box(navy,(.918,1.192,-.844),(.364,.169,.31))
    m.box(metal,(.918,1.303,-.867),(.346,.157,.082))
    m.box(blue,(.918,1.309,-.919),(.287,.113,.035))
    m.box(navy,(-.84,1.135,-.863),(.533,.051,.365),-13)
    for i,c in enumerate((orange,blue,teal)):
        x=-.985+i*.156
        m.cyl(c,(x,1.212,-.901),.067,.106,12)
        m.cyl(foam,(x,1.266,-.901),.07,.024,12)
    m.box(cedar,(-1.286,.88,.57),(.16,1.57,1.53))
    m.box(redwood,(-1.286,1.702,.546),(.212,.088,1.619))

    # A deep window at the second bay and a wall of open cubbies behind it.
    m.box(aqua,(2.54,.616,front),(1.83,1.053,.166))
    m.box(teal,(2.54,2.56,front),(1.83,.529,.166))
    m.quad(glass,(1.672,1.09,front),(1.672,2.36,front),(3.481,2.36,front),(3.481,1.09,front))
    for y in (1.104,2.31):
        m.box(foam,(2.54,y,front),(1.976,.095,.237))
    m.box(foam,(2.648,1.696,front),(.072,1.21,.157))
    m.box(oxide,(2.95,.64,.27),(.84,1.08,.93))
    m.box(teak,(2.95,1.209,.27),(.9,.061,.966))
    for i in range(5):
        x=2.676+.131*i
        m.cyl((mango,rose,mint,blue,coral)[i],(x,1.427,.197),.054,.369,10,top_radius=.051)
        m.cyl(foam,(x,1.643,.197),.036,.068,10)
    m.box(navy,(.974,1.291,2.884),(4.679,2.382,.09))
    for y in (.249,.807,1.37,1.927,2.485):
        m.box(redwood,(.993,y,2.572),(4.638,.092,.592))
        m.box(teak,(.993,y,2.27),(4.662,.074,.031))
    for j in range(7):
        x=-1.278+.759*j
        m.box(cedar,(x,1.37,2.564),(.058,2.302,.551))
        if j==6:continue
        for l in range(4):
            if (j+l)%4==1:continue
            base=.296+l*.558
            for k in range(2+(l+j)%2):
                mat=(mint,coral,foam,mango,blue,teal)[(l+2*j+k)%6]
                m.box(mat,(x+.383,base+.061+k*.121,2.533+.017*k),(.542-.026*k,.117,.415))
                m.box(foam,(x+.554,base+.062+k*.121,2.318+.017*k),(.056,.076,.02))
    for x in (1.322,2.085,2.844):
        m.beam(navy,(x,2.823,1.9),(x,2.48,1.9),.048)
    m.box(navy,(2.082,2.501,1.9),(1.744,.078,.147))
    m.box(lamp,(2.082,2.45,1.9),(1.64,.036,.105))


    # A rack of five rentals on felt feet. Reuse Poppy's lofted construction
    # to keep board lengths, rails, rocker and foil scale consistent in town.
    m.box(navy,(3.315,.17,-1.243),(3.418,.164,.781))
    m.box(cedar,(3.315,.274,-1.243),(3.437,.072,.804))
    for x in (1.66,3.32,4.96):
        m.box(teal,(x,1.013,-.899),(.071,1.48,.078))
    m.box(cedar,(3.317,1.645,-.895),(3.372,.164,.111))
    m.box(navy,(3.317,1.645,-.972),(3.353,.117,.045))
    designs = (
        (2.008, -23, "log", 2.49,.554, rose, foam, mango, 4,"single",teal),
        (2.658,  18, "fish",1.94,.584, mango,blue, coral, 5,"twin",foam),
        (3.308, -19, "egg", 2.34,.565, mint, teal, foam, 3,"single",coral),
        (3.958,  17, "pin", 2.25,.515, coral,foam, blue, 1,"three",navy),
        (4.608, -17, "squash",2.05,.525, blue,mango,mint,4,"three",foam),
    )
    for x,yaw,kind,length,width,body,rail,flash,pattern,fins,fin in designs:
        pose=_upright(x,.322,-1.354,yaw,0,9)
        _board(m,pose,kind,length,width,body,rail,flash,cedar,pattern,fins,fin)
        for side0 in (-1,1):
            m.box(navy,(x+.249*side0,.343,-1.231),(.045,.065,.445))
    for j in range(6):
        x=1.681+j*.65
        m.box(foam,(x,1.629,-1.081),(.047,.054,.308))
    for x in (1.864,4.925):
        m.beam(teal,(x,.135,-1.711),(x,.667,-1.708),.059)
    m.box(navy,(3.394,.619,-1.71),(3.135,.069,.076))
    m.box(bronze,(3.394,.619,-1.751),(3.134,.028,.012))

    # Two sling chairs and a low slatted side table in the waiting bay.
    _chair(m,-4.32,-1.13,-2.68,navy,coral,foam,teak)
    _chair(m,-4.36,-2.77,-.32,navy,teal,foam,teak)
    m.cyl(navy,(-3.661,.12,-1.966),.25,.061,16)
    m.cyl(bronze,(-3.661,.363,-1.966),.045,.464,12)
    m.cyl(cedar,(-3.661,.599,-1.966),.305,.047,20)
    m.cyl(foam,(-3.661,.625,-1.966),.29,.013,20)
    for x,z,mat in ((-3.585,-2.029,coral),(-3.754,-1.928,teal)):
        m.cyl(mat,(x,.711,z),.045,.16,10,top_radius=.058)
        m.cyl(foam,(x,.801,z),.064,.025,12)
        m.beam(wine,(x,.807,z),(x+.019,.927,z-.01),.014)

    # Stripe awnings are separate sewn drops with a piped scalloped edge.
    # Their outer bearings run back to the timber frame, clear of the board noses.
    for a,b,n,colour in ((-5.643,-2.98,7,orange),(1.552,5.625,11,coral)):
        for j in range(n):
            x=a+(b-a)*j/n
            X=a+(b-a)*(j+1)/n
            col=colour if j%2==0 else foam
            _across(m,col,x,X,[(-3.751,2.994),(-2.256,3.404),(-2.256,3.432),(-3.751,3.022)])
            drop=[(x,3.014),(X,3.014)]+[(X-(X-x)*i/8,2.908-.109*sin(tau*i/16))for i in range(9)]
            m.profile(col,drop,-3.767,-3.745)
        for x in (a+.051,b-.051):
            m.beam(navy,(x,2.984,-3.711),(x,3.403,-2.231),.051)
            m.beam(bronze,(x,2.993,-3.678),(x,3.203,-2.238),.041)
            m.beam(navy,(x,3.14,-2.23),(x,_eave(x)-.236,-2.23),.053)
        m.box(navy,((a+b)*.5,2.967,-3.695),(b-a,.052,.059))
        m.box(foam,((a+b)*.5,3.423,-2.263),(b-a,.068,.071))

    # The club sign is a suspended enamel tray with a layered sun-and-swell badge.
    for x in (-2.62,1.63,2.56):
        m.box(navy,(x,3.236,-2.626),(.083,.93,.119))
        m.beam(navy,(x,3.536,-2.673),(x,3.536,-2.12),.065)
    m.profile(navy,[(-2.965,2.953),(-2.815,2.803),(2.65,2.803),(2.65,3.589),
                    (-2.815,3.589),(-2.965,3.443)],-2.868,-2.648)
    for y,h,mat in ((2.838,.04,ivory),(3.517,.071,teal),(3.565,.021,bronze)):
        m.box(mat,(-.246,y,-2.882),(5.112,h,.042))
    m.sign("ARENA",(.416,3.193,-2.902),2.738,.53,color="#ffefa9")
    m.sign("SURF",(-1.947,3.334,-2.903),1.258,.229)
    m.sign("CLUB",(-1.947,3.036,-2.903),1.258,.229)
    m.box(coral,(-1.044,3.184,-2.897),(.058,.525,.035))
    _roundel(m,2.447,3.307,-3.038,navy,foam,mint,mango,coral)

    # Sculpted lit pendants over the till, rental rack and passage.
    for name,x,y,z,_ in LAMPS:
        height=_eave(x)-.12
        m.cyl(bronze,(x,(height+y+.288)/2,z),.019,height-y-.288,10)
        m.cyl(navy,(x,y+.293,z),.085,.134,12)
        m.cyl(orange if x<0 else teal,(x,y+.153,z),.243,.186,18,top_radius=.085)
        m.cyl(bronze,(x,y+.053,z),.247,.037,18)
        m.cyl(lamp,(x,y+.024,z),.202,.044,18,top_radius=.218)

    # The seaward facade faces the queue to return boards. A rinse hose and
    # tray sit beside the passage instead of on its walking centreline.
    for j in range(15):
        y=.193+j*.17
        m.box(aqua if j%4 else teal,(.999,y,3.133),(4.669,.163,.053))
    for x in (-1.294,1.277,3.344):
        m.box(foam,(x,1.467,3.161),(.083,2.765,.057))
    for x in (1.64,2.93):
        m.box(bronze,(x,1.86,3.247),(.053,.21,.197))
    horizontal=_upright(3.256,1.782,3.309,180,90)
    _board(m,horizontal,"fish",2.21,.605,foam,mango,coral,cedar,4,"twin",blue)
    m.box(navy,(2.27,2.532,3.19),(2.189,.359,.049))
    m.sign("RETURNS",(2.27,2.53,3.221),1.833,.183,180)
    m.box(oxide,(-.061,.144,3.361),(1.013,.111,.399))
    for i in range(7):
        m.box(navy,(-.061,.206,3.213+.043*i),(.886,.014,.025))
    m.cyl(metal,(-.05,.786,3.254),.037,1.197,12)
    m.box(bronze,(-.05,1.27,3.374),(.068,.063,.293))
    m.cyl(metal,(-.05,1.227,3.504),.047,.082,12)
    m.box(coral,(-.05,1.392,3.253),(.163,.029,.039))
    for i in range(20):
        def coil(t):
            return .68+.295*cos(t),1+.321*sin(t),3.249
        m.beam(teal,coil(tau*i/20),coil(tau*(i+1)/20),.034)
    m.box(bronze,(.68,1.31,3.224),(.154,.063,.158))
    m.beam(teal,(.962,1.11,3.25),(.971,.488,3.235),.037)
    m.beam(bronze,(.971,.487,3.235),(.904,.381,3.255),.051)

    # Two small tether pennants over the outer finial signal the hire bay
    # above the awning. Both sides are folded fabric with a metal eyelet.
    x,z=4.96,-1.91
    m.cyl(navy,(x,5.011,z),.037,1.759,12,top_radius=.024)
    m.cyl(bronze,(x,5.891,z),.052,.076,12)
    for k,colour in enumerate((orange,teal)):
        y=5.742-k*.352
        m.box(foam,(x-.059,y-.132,z),(.066,.283,.046))
        for j in range(6):
            def sail(i,s):
                t=i/6
                return (x-.087-1.228*t,y-.082*t-.246*(1-.82*t)*s,z+.148*sin(t*4.74+k*.46))
            vs=[sail(j,0),sail(j+1,0),sail(j+1,1),sail(j,1)]
            m.quad(colour,*vs)
            m.quad(colour,*vs[::-1])
