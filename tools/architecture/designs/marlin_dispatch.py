"""Marlin Dispatch, a courier exchange and route office at Puerto Luma.

The lower belt takes inbound parcels from the rear shutter past the reader.
Customers use the two street windows under the gallery, riders have their
own room, bench and return lockers. Static street entrance on the -Z side.
"""

from math import cos, sin, tau, sqrt
from random import Random
from types import SimpleNamespace

from architecture.geometry import polygon


TITLE = "Диспетчерская доставки Marlin"
CATEGORY = "Инфраструктура"
FLOOR = .040
DOOR = -4.36
SASH = -4.625
SIDE = 12.28
BACK = 5.37
BAYS = ((-7.15,-1.62), (1.62,7.15))
SPOTS = (
    ("Marlin sorting", -4.47, 3.17, -2.54, 2.05, 6.7),
    ("Marlin collection", 4.47, 3.17, -2.54, 2.05, 6.7),
    ("Marlin canopy", 0, 3.05, -5.46, 1.53, 5.6),
)
LIGHTS = [
    ({"name": name, "translation": (x, y, z), "rotation": (-sqrt(.5), 0, 0, sqrt(.5))},
     {"type": "spot", "color": (1.0, .84, .63), "intensity": strength, "range": reach,
      "spot": {"innerConeAngle": .49, "outerConeAngle": 1.16}})
    for name, x, y, z, strength, reach in SPOTS
]


def _finishes(m):
    return SimpleNamespace(
        stone=m.mat("Salt aggregate kerb", "#bbafa0", .84, finish="concrete"),
        lime=m.mat("Shell dispatch plaster", "#eddcbb", .82, finish="plaster"),
        ochre=m.mat("Saffron ochre enamel", "#e7a443", .51, .21),
        sea=m.mat("Tide turquoise enamel", "#168581", .43, .23),
        deep=m.mat("Deep Pacific steel", "#204254", .48, .37),
        iron=m.mat("Night blue folded steel", "#293542", .53, .42),
        steel=m.mat("Tarnished zinc", "#849593", .52, .45),
        trim=m.mat("Champagne aluminium", "#d0c3a3", .34, .58),
        dark=m.mat("Rubber bellows and seals", "#202933", .83, .06),
        wood=m.mat("Oil rubbed ash", "#b4774a", .67, finish="wood"),
        paper=m.mat("Bone paper and stencil", "#f7eaca", .67, emission=.055),
        board=m.mat("Marlin parcel board", "#c79055", .82, emission=.054),
        tape=m.mat("Buff parcel tape", "#f1c98b", .80, emission=.057),
        ember=m.mat("Vermilion enamel", "#cc4b32", .54, .12),
        clear=m.mat("Clear plate glass", "#c4e8e1", .14, .055, alpha=.118),
        blue=m.mat("Office anti glare glass", "#83bdc1", .17, .18, .045, .36),
        sky=m.mat("Blue sash glass", "#497686", .21, .29, .085),
        opal=m.mat("Honey opal lens", "#ffe4a8", .32, emission=.90),
        led=m.mat("Jade indicator lens", "#62e2c2", .23, .08, .68),
    )


def _solid(m, mat, a, b, low, high, front, rear):
    m.box(mat, ((a+b)/2, (low+high)/2, (front+rear)/2), (b-a, high-low, rear-front))


def _plate(m, mat, a, b, low, high, z):
    m.quad(mat, (a,low,z), (a,high,z), (b,high,z), (b,low,z))


def _top(m, mat, a, b, y, front, rear):
    m.quad(mat, (a,y,front), (a,y,rear), (b,y,rear), (b,y,front))


def _cross_section(m, mat, zy, west, east):
    outline, cap = polygon(zy)
    left, right = ([(x,y,z) for z,y in outline] for x in (west,east))
    for a, b, c in cap:
        m.tri(mat, left[a],left[b],left[c])
        m.tri(mat, right[c],right[b],right[a])
    for i in range(len(outline)):
        m.quad(mat, right[i-1],right[i],left[i],left[i-1])


def _deck(m, mat, a, b, front, back, low, high, clip):
    m.prism(mat, [(a+clip,front),(b-clip,front),(b,front+clip),(b,back-clip),
                  (b-clip,back),(a+clip,back),(a,back-clip),(a,front+clip)], low, high)


def _badge(m, p, x, y, z, size):
    """Folded open parcel with three wakes. Raised from the enamel backing."""
    for mat, path in (
        (p.paper, [(-.42,.206),(-.029,.410),(.376,.195),(-.024,.009)]),
        (p.ochre, [(-.422,.144),(-.066,-.037),(-.066,-.427),(-.422,-.238)]),
        (p.sea, [(.018,-.042),(.377,.126),(.377,-.241),(.018,-.428)]),
    ):
        m.profile(mat, [(x+a*size,y+b*size) for a,b in path], z-.025,z+.008)
    for i in range(3):
        length = (.23+.089*i)*size
        m.box(p.paper,(x+size*.418+length/2,y+size*(.073-.115*i),z-.004),
              (length,.054*size,.031))


def _foundation(m,p):
    # A 16 mm nose at the public walk rises gently to the 40 mm finished slab.
    _cross_section(m,p.stone,[(-6.222,0),(5.562,0),(5.562,.04),
                   (-6.036,.04),(-6.222,.016)],-12.431,12.431)
    _solid(m,p.lime,-SIDE,SIDE,FLOOR,3.54,-.205,5.035)
    _solid(m,p.stone,-12.34,12.34,3.456,3.754,-4.813,5.416)
    m.box(p.wood,(0,3.448,-2.36),(24.12,.059,4.676))
    # Through walls behind the two sorting windows and the rider entrance.
    for a,b in [(-12.28,-11.91),(-7.48,-7.15),(-1.62,-1.29),
                (1.29,1.62),(7.15,7.48),(11.79,12.28)]:
        _solid(m,p.lime,a,b,FLOOR,3.47,-4.809,-4.364 if a == -SIDE else -.205)
        x = (a+b)/2
        _solid(m,p.stone,a-.024,b+.024,.036,.48,-4.943,-4.69)
        _solid(m,p.ochre,a+.015,b-.015,.48,3.40,-4.879,-4.784)
        for i in (-1,1):
            m.box(p.trim,(x+i*(b-a)*.22,1.906,-4.887),(.028,2.83,.026))
        m.box(p.deep,(x,3.06,-4.933),(b-a+.061,.378,.16))
    # The front of the courier room returns as glazing around the corner.
    # Leave only the two piers either side of the opening on the west end.
    for x in (-7.32,-1.464,1.464,7.32):
        m.box(p.deep,(x,2.654,-4.897),(.232,.105,.094))
        m.box(p.opal,(x,2.557,-4.916),(.155,.133,.085))
        m.box(p.trim,(x,2.477,-4.911),(.19,.035,.092))
    for x in (-9.68,-4.47,0,4.47):
        for dx in (-.69,.69):
            m.box(p.iron,(x+dx,3.365,-2.54),(.035,.156,.036))
        m.box(p.deep,(x,3.293,-2.54),(1.835,.094,.315))
        m.box(p.opal,(x,3.224,-2.54),(1.741,.054,.226))


def _entry(m,p):
    # Set-back pair of glazed leaves with an uninterrupted, level threshold.
    for s in (-1,1):
        m.box(p.deep,(s*1.216,1.705,DOOR-.106),(.136,3.33,.628))
        m.box(p.sea,(s*1.205,1.731,-4.820),(.181,3.377,.129))
        m.box(p.trim,(s*1.115,1.442,DOOR-.015),(.105,2.802,.134))
        m.box(p.iron,(s*.043,1.222,DOOR-.013),(.084,2.366,.091))
        m.box(p.sea,(s*.549,.17,DOOR), (1.035,.25,.118))
        m.box(p.trim,(s*.542,.135,DOOR-.061),(.979,.104,.019))
        m.box(p.sea,(s*.558,2.393,DOOR),(1.035,.115,.121))
        # Offset pull bars bolted through the inner stiles.
        for h in (.90,1.44):
            m.box(p.trim,(s*.150,h,DOOR-.081),(.217,.044,.146))
        m.cyl(p.trim,(s*.226,1.160,DOOR-.151),.027,.738,10)
        _plate(m,p.paper,s*.535-.439,s*.535+.439,1.007,1.047,DOOR-.009)
    # A continuous centre weather strip and low kick plate close the joints.
    m.box(p.dark,(0,1.222,DOOR+.018),(.039,2.373,.062))
    m.box(p.iron,(0,.143,DOOR+.032),(2.182,.211,.059))
    _plate(m,p.clear,-1.09,1.09,.24,2.842,DOOR)
    m.box(p.deep,(0,2.463,DOOR),(2.31,.119,.182))
    m.box(p.deep,(0,2.897,DOOR),(2.531,.176,.173))
    m.box(p.ochre,(0,3.128,-4.492),(2.564,.563,.689))
    m.box(p.iron,(0,2.803,-4.51),(2.508,.097,.642))
    m.box(p.opal,(0,2.748,-4.651),(1.81,.022,.069))
    m.box(p.deep,(1.191,1.191,-4.912),(.149,.296,.092))
    _plate(m,p.led,1.15,1.232,1.242,1.306,-4.963)
    for h in (1.091,1.122,1.153):
        _plate(m,p.trim,1.151,1.232,h,h+.012,-4.964)
    # A check-in kiosk faces arriving riders, in front of the passage to the depot.
    m.box(p.deep,(.174,1.212,-.247),(1.584,2.361,.138))
    m.box(p.sea,(.174,1.194,-.319),(1.432,2.24,.050))
    m.box(p.blue,(.162,1.641,-.358),(1.01,.726,.031))
    m.box(p.trim,(-.398,1.044,-.382),(.22,.052,.082))
    m.box(p.wood,(-.741,.534,-1.906),(.817,.988,.686))
    m.box(p.sea,(-.735,1.057,-1.906),(.914,.103,.75))
    m.box(p.iron,(-.702,1.311,-1.948),(.233,.462,.218))
    m.box(p.dark,(-.702,1.52,-2.013),(.56,.42,.122))
    _plate(m,p.led,-.936,-.469,1.38,1.672,-2.08)
    for i in range(4):
        _plate(m,p.deep,-.882,-.684+.038*i,1.441+i*.044,1.46+i*.044,-2.087)
    m.box(p.ochre,(0,2.458,-.356),(1.914,.196,.353))


def _parcel(m,p,x,z,y,w,h,d,kind):
    # Taped carton, with the packing docket and shipping mark on the public face.
    stock = (p.board,p.tape,p.board,p.sea,p.wood,p.paper)[kind%6]
    band = p.trim if kind%6 == 1 else p.tape if kind%2 == 0 else p.ochre
    m.box(stock,(x,y+h/2,z),(w,h,d))
    a = x+w*(-.26 if kind%3 else .21)
    front = z-d/2
    _plate(m,band,a-.032,a+.032,y,y+h,front-.004)
    _top(m,band,a-.032,a+.032,y+h+.003,front-.004,z+d/2)
    u = x+w*(.19 if kind%3 else -.206)
    width = min(.078,w*.176)
    _plate(m,p.paper,u-width,u+width,y+h*.38,y+h*.81,front-.006)
    _plate(m,p.iron,u-width*.73,u+width*.62,y+h*.54,y+h*.675,front-.009)


def _counter(m,p):
    # Each window has an actual sliding transfer light, shallow steel tray and
    # a clear upper pane. The low rail leaves the sight line to the conveyor open.
    for side,(a,b) in enumerate(BAYS):
        mid = (a+b)/2
        _solid(m,p.stone,a,b,FLOOR,.247,-4.812,-4.05)
        _solid(m,p.sea,a,b,.247,.843,-4.762,-4.027)
        _solid(m,p.iron,a,b,.843,.931,-4.801,-4.017)
        _solid(m,p.lime,a,b,2.636,3.456,-4.785,-4.37)
        m.box(p.trim,(mid,.926,-4.542),(b-a+.035,.075,1.195))
        m.box(p.deep,(mid,2.945,-4.819),(b-a-.046,.47,.151))
        m.box(p.ochre,(mid,2.672,-4.846),(b-a+.013,.073,.178))
        m.sign(("DROP OFF","PICKUP")[side],(mid,2.946,-4.903),2.86,.284,color="#fff0ca")
        for u in (a+.054,mid,b-.054):
            m.box(p.iron,(u,1.792,SASH-.006),(.114,1.731,.213))
            m.box(p.trim,(u,1.810,SASH-.114),(.028,1.665,.022))
        for h in (1.004,2.318,2.612):
            m.box(p.deep,(mid,h,SASH),(b-a+.021,.09 if h<1.1 else .057,.138))
        _plate(m,p.blue,a,b,2.326,2.635,SASH)
        for j in range(2):
            x = mid+(-1 if not j else 1)*(b-a)*.25
            l,r = x-1.361,x+1.361
            _plate(m,p.clear,l,r,1.01,2.314,SASH)
            # Pairs of tracks and a pull below each sliding lower sash.
            for off in (-.68,.68):
                m.box(p.trim,(x+off,1.153,-4.671),(.039,.274,.114))
                m.box(p.iron,(x+off,.704,-4.865),(.066,.382,.253))
                m.beam(p.iron,(x+off,.541,-4.797),(x+off,.888,-5.205),.064)
            m.box(p.deep,(x,1.281,-4.669),(1.389,.044,.116))
            m.box(p.trim,(x,1.236,-4.754),(.283,.034,.077))
            m.box(p.deep,(x,.884,-5.011),(1.764,.111,.62))
            m.box(p.wood,(x,.947,-5.021),(1.793,.056,.635))
            m.box(p.steel,(x,.977,-4.863),(1.253,.011,.384))
            for off in (-.999,.999):
                m.box(p.ochre,(x+off,.542,-4.775),(.042,.558,.028))
            m.box(p.iron,(x+.925,1.147,-4.807),(.212,.356,.156))
            _plate(m,p.led,x+.861,x+.992,1.193,1.275,-4.89)
            for k in range(3):
                _plate(m,p.trim,x+.86,x+.994,1.065+k*.036,1.083+k*.036,-4.891)
            m.box(p.deep,(x,2.415,-4.719),(.452,.216,.107))
            m.box(p.led if j!=side else p.ochre,(x,2.42,-4.778),(.304,.059,.022))
            # The scale and label printer leave most of the view open.
            m.box(p.dark,(x-.807,1.009,-4.283),(.48,.092,.408))
            m.box(p.steel,(x-.808,1.087,-4.293),(.423,.068,.321))
            if j != side:
                _parcel(m,p,x-.8,-4.274,1.121,.329,.218,.26,side)
            else:
                m.box(p.paper,(x-.789,1.126,-4.237),(.329,.016,.232))
        for u in (a+.348,b-.348):
            m.box(p.iron,(u,2.94,-4.905),(.195,.204,.039))
            m.box(p.opal,(u,2.94,-4.933),(.109,.112,.033))


def _sort(m,p):
    # Conveyor upstand, return and free rollers. Each exposed half cylinder
    # replaces the hidden portion in the belt bed.
    for x in (-6.77,-4.49,-1.99):
        for z in (-2.014,-1.462):
            m.box(p.iron,(x,.467,z),(.089,.848,.089))
            m.box(p.ochre,(x,.089,z),(.161,.095,.15))
    m.box(p.dark,(-4.364,.885,-1.742),(5.118,.159,.664))
    for z in (-2.093,-1.391):
        m.box(p.steel,(-4.36,.897,z),(5.132,.172,.078))
        m.box(p.ochre,(-4.36,.851,z-.038),(5.119,.043,.024))
    for i in range(36):
        x = -6.822+i*.14
        for j in range(4):
            t, u = tau*j/8, tau*(j+1)/8
            def pt(a,z):
                return x+.064*cos(a), .955+.064*sin(a), z
            m.quad(p.trim if i%4==0 else p.steel,pt(t,-2.059),pt(u,-2.059),
                   pt(u,-1.429),pt(t,-1.429))
    m.box(p.iron,(-6.48,.852,-.839),(.831,.23,1.142))
    m.box(p.dark,(-6.48,.989,-.839),(.712,.051,1.147))
    for x in (-6.869,-6.085):
        m.box(p.ochre,(x,1.030,-.836),(.064,.112,1.147))
    m.box(p.iron,(-6.474,1.218,-.244),(1.166,1.178,.113))
    _plate(m,p.dark,-6.903,-6.065,.975,1.634,-.311)
    for x,w,h,k in ((-6.437,.534,.40,3),(-5.614,.673,.367,0),
                    (-4.825,.469,.246,4),(-3.343,.426,.303,1),(-2.405,.695,.383,2)):
        _parcel(m,p,x,-1.755,1.019,w,h,.456,k)
    _parcel(m,p,-6.479,-.766,1.0145,.402,.277,.533,2)
    # A scanner bridge, its status beacon and a tilted console.
    for z in (-2.106,-1.389):
        m.box(p.sea,(-3.741,1.357,z),(.192,.996,.112))
    m.box(p.deep,(-3.741,1.824,-1.744),(.324,.19,.903))
    m.box(p.opal,(-3.741,1.713,-1.744),(.181,.041,.556))
    m.cyl(p.led,(-3.741,1.975,-1.735),.053,.124,8)
    m.box(p.iron,(-3.741,1.419,-2.234),(.509,.331,.213))
    _plate(m,p.led,-3.94,-3.57,1.316,1.531,-2.345)
    for i in range(4):
        _plate(m,p.deep,-3.902,-3.659+.016*i,1.347+i*.041,1.366+i*.041,-2.350)
    m.box(p.ember,(-3.742,1.114,-2.182),(.091,.088,.08))
    # Aboard the parcel room wall, the live route colours double as sorting keys.
    _solid(m,p.sea,-5.72,-1.97,.896,2.694,-.244,-.201)
    _solid(m,p.deep,-5.597,-2.117,1.506,2.585,-.295,-.229)
    for i in range(5):
        h = 2.396-i*.179
        _plate(m,(p.ochre,p.paper,p.sea,p.ember,p.led)[i],-5.415,-5.22,h-.052,h+.057,-.302)
        for j,x in enumerate((-5.072,-4.04,-3.05)):
            _plate(m,p.paper if j<2 else p.led,x,x+.457+(i*j%3)*.128,h-.019,h+.03,-.302)


def _pickup(m,p):
    # Mixed-size, individually labelled parcels on open steel shelves.
    _solid(m,p.deep,1.813,7.004,.063,2.711,-.261,-.204)
    for x in (1.888,3.56,5.235,6.905):
        m.box(p.ochre,(x,1.355,-.526),(.083,2.623,.557))
    rng = Random(1327)
    for i in range(5):
        y = .263+i*.478
        m.box(p.steel,(4.392,y,-.527),(5.066,.054,.612))
        m.box(p.wood,(4.392,y,-.828),(5.082,.065,.044))
        for j in range(3):
            start = 1.976+1.676*j
            for k in range(3):
                if (k*2+i+j*4)%7==0:
                    continue
                x = start+.258+k*.507+rng.uniform(-.036,.025)
                _parcel(m,p,x,-.561,y+.027,rng.uniform(.31,.43),rng.uniform(.158,.384),
                        rng.uniform(.302,.482),rng.choice((0,0,1,1,2,3,4,5)))
    # Cart with swivel wheels, a folded metal push handle and a cage of
    # tall parcels in the foreground. An aisle separates it from the rack.
    cx,cz = 5.798,-2.142
    for s in (-1,1):
        for d in (-1,1):
            x,z = cx+.531*s,cz+.265*d
            m.box(p.iron,(x,.174,z),(.067,.141,.10))
            m.profile(p.dark,[(x+.084*cos(tau*i/10),.124+.084*sin(tau*i/10))
                              for i in range(10)],z-.04,z+.04)
        m.box(p.iron,(cx+s*.602,.866,cz+.31),(.051,1.309,.047))
        m.box(p.steel,(cx+s*.602,.836,cz-.315),(.047,1.263,.043))
        m.box(p.iron,(cx+s*.602,1.451,cz),(.057,.044,.682))
        for d in (-.166,0,.166):
            m.box(p.steel,(cx+s*.603,.837,cz+d),(.016,1.236,.017))
    for h in (.28,.95):
        m.box(p.sea,(cx,h,cz),(1.284,.093,.704))
        m.box(p.ochre,(cx,h,cz-.355),(1.219,.053,.022))
    m.box(p.iron,(cx,1.472,cz+.312),(1.262,.047,.048))
    m.box(p.dark,(cx,1.471,cz+.314),(.642,.064,.062))
    for a,h,w,k in [(-.284,.362,.49,0),(.256,.457,.462,3)]:
        _parcel(m,p,cx+a,cz,.9965,w,h,.514,k)
        _parcel(m,p,cx+a,cz,.3265,w*.85,.423,.542,k+1)
    # Open packing table, label printer and outgoing carton.
    m.box(p.wood,(2.571,.865,-2.074),(1.441,.104,.72))
    for x in (1.986,3.161):
        m.box(p.iron,(x,.426,-2.074),(.063,.783,.604))
    m.box(p.sea,(2.158,1.021,-2.127),(.428,.209,.426))
    m.box(p.paper,(2.156,1.181,-2.066),(.329,.111,.052))
    _parcel(m,p,2.873,-2.132,.917,.592,.32,.377,0)


def _couriers(m,p):
    a,b = -11.91,-7.48
    _solid(m,p.stone,a,b,FLOOR,.278,-4.783,-4.376)
    _solid(m,p.lime,a,b,2.669,3.465,-4.782,-4.363)
    _plate(m,p.clear,a,b,.266,2.687,SASH)
    for x in (a+.051,-10.387,-9.01,b-.051):
        m.box(p.deep,(x,1.454,SASH),(.097,2.466,.191))
    for h in (.298,2.317,2.646):
        m.box(p.trim,(-9.696,h,SASH-.061),(4.426,.073,.136))
    m.box(p.sea,(-9.697,2.956,-4.813),(4.355,.459,.129))
    m.sign("COURIERS",(-9.698,2.962,-4.887),2.755,.259,color="#fff0ca")
    # External bench under the shelter, set aside from the entrance queue.
    for x in (-10.969,-8.468):
        m.box(p.iron,(x,.085,-5.104),(.19,.091,.545))
        m.box(p.deep,(x,.251,-5.106),(.104,.298,.137))
        m.beam(p.deep,(x,.368,-5.266),(x,.868,-4.807),.081,.059)
    for z in (-5.250,-5.081,-4.912):
        m.box(p.wood,(-9.72,.476,z),(3.274,.072,.149))
    m.box(p.deep,(-9.72,.397,-5.105),(3.228,.108,.198))
    for h in (.682,.822):
        m.box(p.wood,(-9.72,h,-4.923+(h-.686)*.69),(3.272,.124,.065))
    # A perching desk in the riders' room. The two helmets have different shells.
    for x in (-11.239,-8.197):
        m.box(p.sea,(x,.569,-2.523),(.11,1.064,.617))
    m.box(p.wood,(-9.695,1.133,-2.498),(3.509,.081,.773))
    for x,mat in ((-10.66,p.ochre),(-8.535,p.ember)):
        m.cyl(p.dark,(x,1.219,-2.52),.165,.098,12,.185)
        for h,r,t in ((1.302,.186,.168),(1.38,.168,.11),(1.4375,.11,.036)):
            m.cyl(mat,(x,h,-2.52),r,.078 if h<1.43 else .037,12,t)
        m.box(p.deep,(x,1.283,-2.674),(.275,.072,.109))
    m.box(p.dark,(-9.558,1.189,-2.711),(.533,.038,.268))
    m.box(p.iron,(-9.556,1.347,-2.593),(.522,.325,.033))
    _plate(m,p.sea,-9.781,-9.328,1.225,1.463,-2.613)
    for x in (-10.524,-8.913):
        m.cyl(p.deep,(x,.347,-1.774),.049,.621,8)
        m.cyl(p.iron,(x,.077,-1.774),.203,.069,10)
        m.cyl(p.ochre,(x,.688,-1.774),.206,.081,12)
    # Route diagram with colours matching the sorting keys.
    m.box(p.deep,(-10.078,1.778,-.257),(2.946,1.646,.108))
    m.box(p.lime,(-10.08,1.774,-.317),(2.775,1.486,.019))
    for j,path in enumerate([
        [(-11.374,1.291),(-10.94,1.725),(-9.747,1.725),(-9.074,2.327)],
        [(-11.353,2.149),(-10.543,2.149),(-9.854,1.443),(-9.007,1.443)],
        [(-10.87,1.185),(-10.547,1.508),(-10.547,2.148),(-10.216,2.432)],
    ]):
        for k,((u,y),(v,h)) in enumerate(zip(path,path[1:])):
            m.beam((p.sea,p.ochre,p.ember)[j],(u,y,-.334-j*.003),(v,h,-.334-j*.003),.011+.002*k,.045)
            m.box(p.deep,(u,y,-.337-j*.003),(.074,.074,.032))
    m.box(p.iron,(-8.134,2.27,-.361),(.89,.076,.327))
    # Two reflective vests on the grab rail.
    for x,mat in ((-8.341,p.ochre),(-7.914,p.ember)):
        m.box(p.steel,(x,2.183,-.391),(.028,.158,.066))
        m.profile(mat,[(x+dx,y) for dx,y in [(-.201,1.446),(.202,1.446),(.154,1.887),
                  (.183,2.042),(.091,2.136),(0,2.051),(-.096,2.136),(-.18,2.041),(-.143,1.875)]],
                  -.485,-.318)
        for y in (1.582,1.704):
            _plate(m,p.paper,x-.171,x+.171,y,y+.034,-.493)
        _plate(m,p.iron,x-.013,x+.013,1.453,2.05,-.502)


def _lockers(m,p):
    # Electronic after-hours collection, with short, medium and oversize doors.
    _solid(m,p.deep,7.48,11.79,FLOOR,3.463,-4.695,-4.224)
    _solid(m,p.stone,7.466,11.802,.037,.271,-5.006,-4.557)
    m.box(p.iron,(9.635,1.438,-4.804),(4.22,2.338,.383))
    m.box(p.ochre,(9.635,2.633,-4.908),(4.332,.138,.392))
    m.box(p.sea,(9.635,2.959,-4.811),(4.171,.456,.275))
    m.sign("LOCKERS",(9.636,2.966,-4.957),2.502,.26,color="#fff0ca")
    for j in range(7):
        x = 7.864+j*.589
        if j==3:
            m.box(p.ochre,(x,1.441,-5.004),(.566,2.219,.087))
            m.box(p.deep,(x,1.443,-5.07),(.468,.817,.116))
            _plate(m,p.led,x-.197,x+.197,1.386,1.785,-5.136)
            for k in range(4):
                _plate(m,p.deep,x-.144,x+.113-.018*k,1.488+.055*k,1.504+.055*k,-5.141)
            m.box(p.iron,(x,1.168,-5.143),(.231,.095,.102))
            m.box(p.led,(x,1.145,-5.198),(.103,.018,.008))
            continue
        heights = (.637,.536,.42,.3,.34) if j%2 else (.716,.717,.369,.431)
        low = .314
        for i,h in enumerate(heights):
            mat = p.sea if (i+j)%3 else p.deep
            m.box(mat,(x,low+h*.5,-5.013),(.565,h-.018,.062))
            _plate(m,p.paper,x+.146,x+.237,low+h-.109,low+h-.068,-5.049)
            _plate(m,p.trim,x-.237,x-.108,low+h*.48,low+h*.48+.035,-5.051)
            low+=h


def _sides(m,p):
    # West daylight returns around the riders' room.
    for y,h in ((.04,.461),(2.649,3.458)):
        _solid(m,p.lime,-SIDE,-11.91,y,h,-4.364,-.415)
    _solid(m,p.lime,-SIDE,-11.91,.04,3.458,-.415,-.205)
    m.quad(p.clear,(-12.137,.451,-.357),(-12.137,2.678,-.357),
           (-12.137,2.678,-4.434),(-12.137,.451,-4.434))
    for y in (.469,2.314,2.63):
        m.box(p.deep,(-12.197,y,-2.375),(.214,.089,4.14))
    for z in (-4.362,-2.975,-1.67,-.427):
        m.box(p.trim,(-12.191,1.564,z),(.209,2.23,.071))
    for s in (-1,1):
        m.box(p.stone,(s*12.296,.219,.268),(.135,.356,9.521))
        m.box(p.sea,(s*12.295,3.178,.311),(.175,.448,9.728))
        # Seamed panels and paired high windows on the sorting hall.
        for j in range(2):
            z = 1.195+j*2.489
            m.box(p.iron,(s*12.327,2.159,z),(.146,1.126,2.031))
            m.box(p.sky,(s*12.405,2.166,z),(.026,.948,1.866))
            m.box(p.trim,(s*12.425,2.149,z),(.094,1.083,.076))
            m.box(p.steel,(s*12.467,1.595,z),(.273,.08,2.091))
            m.box(p.ochre,(s*12.565,2.781,z),(.676,.092,2.243))
            for d in (-.81,.81):
                m.beam(p.iron,(s*12.35,2.445,z+d),(s*12.785,2.746,z+d),.064)
            for i in (-1,0,1):
                m.box(p.steel,(s*12.297,.912,z+i*.698),(.041,.992,.026))
        for z in (-.156,2.403,4.87):
            m.box(p.ochre,(s*12.339,1.888,z),(.192,2.987,.138))
        # The downpipe elbows run out clear of the foundation flashing.
        x,z = s*12.569,4.813
        m.cyl(p.steel,(x,3.915,z),.069,7.108,9)
        m.beam(p.steel,(x,.398,z),(x+s*.248,.144,z),.127)
        for h in (.893,2.693,4.672,6.682):
            m.box(p.deep,(s*12.386,h,z),(.562,.092,.158))
    # Mechanically ventilated switchroom behind the parcel lockers.
    m.box(p.stone,(12.419,.559,-2.386),(.352,.398,3.221))
    m.box(p.deep,(12.456,1.651,-2.39),(.392,1.907,3.016))
    for z in (-3.119,-1.659):
        m.box(p.dark,(12.665,1.639,z),(.051,1.716,1.293))
        for i in range(9):
            h = .905+i*.178
            m.beam(p.steel,(12.738,h,z-.604),(12.738,h,z+.604),.128,.074)
        m.box(p.ochre,(12.742,2.491,z),(.218,.088,1.387))
    m.box(p.steel,(12.487,2.644,-2.383),(.647,.085,3.206))


def _rear(m,p):
    # Closed sectional doors for the vans and a separate staff entrance.
    for a,b in [(-SIDE,-10.77),(-6.593,-5.726),(-1.552,.974),(2.379,SIDE)]:
        _solid(m,p.lime,a,b,.04,3.456,5.035,BACK)
        _solid(m,p.stone,a-.019,b+.019,.037,.41,5.36,5.432)
    for x in (-8.68,-3.64):
        m.box(p.deep,(x,3.256,5.281),(4.492,.384,.628))
        m.box(p.sea,(x,1.581,5.135),(4.229,3.084,.151))
        m.box(p.dark,(x,.127,5.205),(4.135,.173,.139))
        for i in range(1,7):
            m.box(p.deep,(x,.158+i*.429,5.224),(4.107,.046,.057))
        for k in (-1,0,1):
            u = x+1.151*k
            m.box(p.dark,(u,2.088,5.245),(.992,.357,.103))
            m.box(p.sky,(u,2.088,5.301),(.89,.251,.021))
        for s in (-1,1):
            u = x+s*2.087
            m.box(p.iron,(u,1.626,5.314),(.146,3.167,.311))
            m.box(p.ochre,(u,.661,5.469),(.171,1.231,.131))
            for h in (.411,.741,1.071):
                m.box(p.dark,(u,h,5.538),(.182,.094,.018))
        m.box(p.iron,(x+2.332,1.787,5.432),(.175,.463,.191))
        for j,mat in enumerate((p.led,p.ember)):
            m.box(mat,(x+2.332,1.708+.177*j,5.538),(.095,.094,.04))
        m.box(p.iron,(x,3.165,5.589),(1.274,.186,.116))
        m.box(p.opal,(x,3.144,5.654),(1.126,.077,.025))
    # Extension over the loading doors. All fins end within the drain line.
    _deck(m,p.iron,-11.535,-.623,5.283,6.289,3.415,3.574,.137)
    _deck(m,p.ochre,-11.548,-.610,5.269,6.316,3.574,3.657,.137)
    for x in (-11.15,-6.198,-.947):
        m.beam(p.deep,(x,2.738,5.379),(x,3.474,6.167),.115)
    _solid(m,p.sea,.974,2.379,2.425,3.457,5.035,5.346)
    m.box(p.deep,(1.673,1.25,5.194),(1.445,2.419,.261))
    m.box(p.sea,(1.68,1.224,5.333),(1.216,2.282,.063))
    m.box(p.sky,(1.668,1.656,5.382),(.831,.767,.063))
    m.box(p.trim,(2.154,1.072,5.436),(.235,.051,.157))
    m.box(p.iron,(1.674,2.504,5.721),(2.11,.135,.981))
    m.box(p.opal,(1.677,2.426,5.768),(1.189,.068,.14))
    for x in (4.064,7.263,10.451):
        m.box(p.deep,(x,2.197,5.424),(2.668,1.193,.156))
        for dx in (-.632,.632):
            m.box(p.sky,(x+dx,2.209,5.514),(1.204,.994,.037))
        m.box(p.steel,(x,1.559,5.524),(2.839,.111,.469))
        m.box(p.ochre,(x,2.831,5.638),(2.882,.089,.714))
    # Guide rails protect the low staff windows from reversing vans.
    for x in (3.341,5.926,8.484,11.028):
        m.cyl(p.deep,(x,.472,5.816),.069,.876,8)
        m.cyl(p.steel,(x,.063,5.816),.124,.126,8)
    m.box(p.ochre,(7.188,.866,5.816),(7.816,.099,.098))
    m.box(p.deep,(7.188,.533,5.816),(7.812,.061,.071))


def _porch(m,p):
    # Cantilevered slab doubles as the gallery deck. Recessed cedar
    # soffit, box gutter and a projecting enamel fascia read separately.
    _deck(m,p.deep,-12.742,12.742,-6.206,5.599,3.593,4.031,.446)
    _deck(m,p.steel,-12.778,12.778,-6.236,5.635,4.031,4.102,.457)
    _deck(m,p.wood,-12.609,12.609,-6.130,-4.513,3.373,3.598,.388)
    _deck(m,p.ochre,-12.821,12.821,-6.263,-4.735,3.477,3.677,.442)
    _deck(m,p.iron,-12.717,12.717,-6.280,-5.711,3.290,3.499,.196)
    for x in (-11.971,-7.322,-1.466,1.466,7.322,11.974):
        _cross_section(m,p.deep,[(-6.101,3.20),(-4.846,2.889),(-4.727,2.936),
                       (-4.727,3.448),(-6.101,3.391)],x-.077,x+.077)
        m.box(p.ochre,(x,3.245,-6.071),(.174,.089,.111))
    for x in (-9.693,-4.457,4.457,9.693):
        m.box(p.iron,(x,3.319,-5.569),(2.359,.123,.249))
        m.box(p.opal,(x,3.252,-5.568),(2.181,.044,.162))
    m.box(p.deep,(0,3.243,-5.46),(1.517,.317,.305))
    m.box(p.opal,(0,3.097,-5.46),(1.374,.064,.209))
    # Centre marquee hangs between the two deep fascia returns.
    m.profile(p.trim,[(-4.166,3.234),(4.166,3.234),(4.413,3.999),
                      (4.167,4.227),(-4.167,4.227),(-4.413,3.999)],-6.306,-6.079)
    m.profile(p.deep,[(-4.121,3.289),(4.121,3.289),(4.347,3.976),
                      (4.145,4.168),(-4.145,4.168),(-4.347,3.976)],-6.324,-6.29)
    _badge(m,p,3.321,3.735,-6.332,.912)
    m.sign("MARLIN DISPATCH",(-.511,3.744,-6.336),6.642,.504,color="#fff0ca")
    for s in (-1,1):
        m.box(p.ochre,(s*8.367,3.864,-6.223),(7.365,.044,.065))
        for k in range(5):
            x = s*(11.9-k*1.556)
            m.box(p.trim,(x,3.775,-6.218),(.036,.493,.045))


def _ribbon(m,p,x0,x1,front,back,low,high,nx,nz):
    """Single glazing sheet at each elevation with four solid reveals.
    All floor and ceiling panels meet the back of the window frames.
    """
    for z,side in ((front,-1),(back,1)):
        order = (x0,x1) if side<0 else (x1,x0)
        _plate(m,p.blue,*order,low,high,z)
        for i in range(nx+1):
            x = x0+(x1-x0)*i/nx
            m.box(p.deep,(x,(low+high)/2,z+side*.029),(.088,high-low+.116,.159))
        for h in (low,high-.432,high):
            m.box(p.iron,((x0+x1)/2,h,z+side*.047),(x1-x0+.139,.084,.144))
    for x,side in ((x0,-1),(x1,1)):
        a,b = (front,back) if side>0 else (back,front)
        m.quad(p.blue,(x,low,a),(x,high,a),(x,high,b),(x,low,b))
        for i in range(1,nz):
            z = front+(back-front)*i/nz
            m.box(p.deep,(x+side*.031,(low+high)/2,z),(.149,high-low+.112,.081))
        for h in (low,high-.425,high):
            m.box(p.iron,(x+side*.043,h,(front+back)/2),(.129,.079,back-front+.071))


def _stations(m,p,x,z,y,n,pitch):
    # Window-facing dispatch desks, tapered monitor stands and high-backed chairs.
    m.box(p.wood,(x,y+.798,z),(n*pitch,.083,.891))
    for s in (-1,1):
        m.box(p.iron,(x+s*(n*pitch/2-.153),y+.38,z),(.146,.773,.734))
    for j in range(n):
        xx=x+(j-(n-1)/2)*pitch
        m.box(p.steel,(xx,y+.984,z-.08),(.092,.309,.119))
        m.box(p.dark,(xx,y+1.227,z-.11),(.642,.39,.096))
        m.box(p.sea,(xx,y+.986,z+.731),(.448,.507,.123))
        m.box(p.iron,(xx,y+.627,z+.644),(.093,1.254,.111))
        m.box(p.sea,(xx,y+.504,z+.635),(.443,.061,.489))


def _gallery(m,p):
    # A full-depth route office overlooks the gallery and the van yard.
    _solid(m,p.sea,-11.931,9.532,4.093,4.183,-3.842,5.109)
    for a,b in ((-11.931,-.912),(.449,9.532)):
        _solid(m,p.sea,a,b,4.183,4.632,-3.842,-3.652)
    _solid(m,p.sea,-11.931,9.532,4.183,4.632,4.92,5.109)
    _solid(m,p.sea,-11.931,-11.77,4.183,4.632,-3.652,4.92)
    _ribbon(m,p,-11.841,9.43,-3.758,5.027,4.618,7.091,13,6)
    _solid(m,p.deep,-11.948,9.568,7.062,7.466,-3.856,5.16)
    _solid(m,p.lime,-11.803,9.541,4.178,7.132,.938,1.203)
    for x in (-7.906,-.625,6.130):
        _stations(m,p,x,-2.515,4.183,3,1.408)
        m.box(p.opal,(x,6.973,-1.723),(3.139,.197,.216))
    for x in (-8.827,-4.698,1.298,6.164):
        m.box(p.wood,(x,4.856,3.748),(2.34,1.356,.65))
        m.box(p.opal,(x,6.999,3.045),(1.961,.181,.227))
    # Gallery door from the office, clear of the vertical louvres.
    m.box(p.deep,(-.233,5.457,-3.915),(1.623,2.711,.148))
    m.box(p.sea,(-.234,5.35,-4.003),(1.408,2.446,.066))
    m.box(p.sky,(-.234,5.795,-4.049),(1.126,1.284,.046))
    m.box(p.trim,(.262,5.067,-4.084),(.225,.053,.131))
    # A handrail behind the screen picks out the clear intervals between fins.
    for x in (-11.867,-9.084,-6.144,-3.174,-1.161,1.003,3.193,6.279,9.254):
        m.box(p.iron,(x,4.625,-5.377),(.072,1.104,.082))
    for y,thick in ((4.579,.051),(5.171,.087)):
        m.box(p.trim,(-1.305,y,-5.377),(21.169,thick,.087))
        for x in (-11.867,9.254):
            m.box(p.iron,(x,y,-4.564),(.075,thick-.007,1.59))
    for q,(x0,count,step) in enumerate(((-11.941,5,.505),(-8.339,5,.518),
                                      (-4.259,5,.548),(1.091,6,.517),(5.481,7,.564))):
        for j in range(count):
            x=x0+j*step
            # The return of each dark folded blade catches a thin edge of sky.
            dx = .191 if q<3 else -.191
            fin = [(x-.046,-5.839),(x+.046,-5.839),(x+dx+.046,-5.156),(x+dx-.046,-5.156)]
            m.prism(p.iron,fin,4.098,7.348)
            m.box(p.deep,(x,5.714,-5.82),(.126,3.245,.107))
            m.box(p.steel,(x+(-.042 if dx>0 else .042),5.725,-5.875),(.03,3.196,.021))
    # End grilles and a second bank of ribs modulate the rear elevation.
    for j in range(10):
        z=-3.645+.905*j
        m.box(p.iron,(-12.2,5.743,z),(.684,3.347,.105),-18)
    for j in range(14):
        x=-11.838+j*1.637
        m.box(p.deep,(x,5.831,5.249),(.121,3.176,.384))
    m.box(p.ochre,(-1.23,6.842,5.388),(21.642,.094,.527))
    _deck(m,p.iron,-12.889,12.889,-6.027,5.757,7.314,7.602,.656)
    _deck(m,p.sea,-12.947,12.947,-6.068,5.809,7.593,7.718,.688)
    _deck(m,p.trim,-12.993,12.993,-6.106,5.86,7.713,7.803,.717)
    _deck(m,p.steel,-12.88,12.88,-5.997,5.738,7.798,7.855,.664)


def _watch(m,p):
    # The upper operations room is set back from the louvred level. A wide
    # eyebrow protects the strip of blue glass without closing the long view.
    _deck(m,p.ochre,-9.241,9.708,-3.541,2.964,7.841,8.491,.252)
    _ribbon(m,p,-9.018,9.524,-3.407,2.851,8.447,10.713,11,4)
    _solid(m,p.lime,-8.896,9.554,8.484,10.764,.609,.802)
    _solid(m,p.deep,-9.152,9.685,10.678,10.841,-3.527,2.995)
    for x in (-5.801,.092,6.153):
        _stations(m,p,x,-2.083,8.492,3,1.533)
        m.box(p.opal,(x,10.601,-.822),(3.341,.164,.292))
        m.box(p.opal,(x,10.612,1.943),(2.735,.164,.195))
        m.box(p.wood,(x,9.104,1.463),(2.749,1.24,.507))
        m.box(p.deep,(x,9.886,.545),(3.614,.911,.115))
        for j in range(3):
            u=x-1.446+j*.915
            _plate(m,p.sea,u,u+.648,9.641,10.135,.478)
            _plate(m,p.led,u,u+.299,9.595,9.621,.472)
    for x in (-8.91,-5.684,-2.323,1.06,4.447,7.802):
        m.beam(p.deep,(x,10.246,-3.429),(x,10.775,-4.367),.094,.105)
    _deck(m,p.wood,-9.625,9.738,-4.56,3.582,10.751,10.895,.462)
    _deck(m,p.iron,-9.741,9.814,-4.674,3.684,10.889,11.169,.494)
    _deck(m,p.ochre,-9.822,9.862,-4.732,3.747,11.161,11.293,.514)
    _deck(m,p.trim,-9.837,9.877,-4.743,3.758,11.28,11.362,.514)
    _deck(m,p.steel,-9.652,9.677,-4.574,3.601,11.346,11.391,.471)
    m.box(p.deep,(.134,8.369,-3.595),(17.96,.122,.161))
    for k in range(19):
        x=-9.2+1.019*k
        m.box(p.iron,(x,11.414,-.439),(.037,.053,7.889))
    # Paired raised smoke vents and roof access.
    for x in (-4.615,1.495):
        _deck(m,p.iron,x-1.811,x+1.811,-1.03,.916,11.389,11.568,.127)
        _deck(m,p.sky,x-1.693,x+1.693,-.909,.789,11.561,11.691,.089)
        for dx in (-.915,0,.915):
            m.box(p.trim,(x+dx,11.696,-.059),(.059,.053,1.768))
    m.box(p.deep,(7.495,11.579,1.804),(1.504,.386,1.616))
    m.box(p.steel,(7.495,11.802,1.804),(1.579,.102,1.685))
    m.box(p.ochre,(7.495,11.877,1.035),(.543,.081,.068))


def _core(m,p):
    # Ochre stair and service spine. Narrow return windows rise with the flights.
    _deck(m,p.ochre,9.383,12.313,-5.149,5.257,4.086,11.923,.23)
    _deck(m,p.iron,9.259,12.436,-5.27,5.377,11.911,12.062,.273)
    _deck(m,p.trim,9.203,12.492,-5.326,5.431,12.044,12.134,.304)
    _deck(m,p.steel,9.417,12.289,-5.101,5.227,12.127,12.161,.207)
    m.box(p.deep,(10.871,7.987,-5.181),(2.11,7.914,.207))
    m.box(p.iron,(10.864,10.455,-5.317),(2.228,2.405,.195))
    _badge(m,p,10.628,10.533,-5.422,1.58)
    for y in (4.829,6.04,8.052):
        m.box(p.sky,(10.867,y+.429,-5.284),(1.702,.942,.078))
        for dx in (-.566,0,.566):
            m.box(p.sea,(10.867+dx,y+.436,-5.321),(.057,1.032,.137))
    for x in (9.946,11.793):
        m.box(p.sea,(x,6.703,-5.371),(.144,5.196,.342))
        m.box(p.trim,(x,6.691,-5.552),(.046,5.161,.052))
    for y in (4.206,5.875,7.191,8.981):
        m.box(p.trim,(10.851,y,-5.36),(1.888,.084,.269))
    for z in (-3.848,-2.668,.729,1.911):
        m.box(p.iron,(12.357,7.999,z),(.124,7.937,.137))
    for z in (-3.235,1.303):
        for y in (4.541,6.087,8.393,10.229):
            m.box(p.iron,(12.371,y+.562,z),(.145,1.268,.938))
            m.box(p.sky,(12.468,y+.562,z),(.063,1.119,.825))
            m.box(p.trim,(12.501,y+.243,z),(.098,.057,.949))
            m.box(p.sea,(12.593,y+.008,z),(.418,.091,1.034))
    # Side blade aimed along the dock road.
    m.box(p.deep,(12.448,8.878,-.96),(.298,1.406,2.927))
    m.box(p.sea,(12.594,8.411,-.96),(.061,.155,2.926))
    m.sign("MARLIN",(12.607,9.017,-.958),2.428,.515,-90,"#fff0ca")
    for j in range(7):
        z=2.416+j*.37
        m.box(p.deep,(12.455,7.989,z),(.427,7.833,.098),14)
    # Back of the spine carries a louvred shaft and maintenance landings.
    for h in (5.76,9.81):
        m.box(p.iron,(10.883,h,5.291),(1.628,2.237,.151))
        for i in range(8):
            m.box(p.steel,(10.883,h-.886+i*.254,5.443),(1.482,.107,.194))
        m.box(p.sea,(10.883,h-1.134,5.503),(1.889,.132,.583))
    # Compact radio whip and cable riser behind the parapet.
    m.box(p.iron,(10.84,12.285,3.924),(.926,.27,.831))
    m.cyl(p.steel,(10.84,12.563,3.924),.068,.417,10)
    m.cyl(p.ember,(10.84,12.783,3.924),.092,.075,10)
    m.cyl(p.opal,(10.84,12.872,3.924),.079,.121,10,.06)


def _roof(m,p):
    # HVAC yard on the west shoulder. The perimeter rail follows the service path.
    for a,b,n in [((-12.225,-4.654),(-12.225,4.952),6),
                  ((-12.225,4.952),(9.287,4.952),12),
                  ((-12.225,-4.654),(-9.417,-4.654),2)]:
        for i in range(0 if a[0]==b[0] else 1,n+1):
            u=i/n
            m.box(p.iron,(a[0]+u*(b[0]-a[0]),8.386,a[1]+u*(b[1]-a[1])),(.069,1.078,.069))
        for h in (8.308,8.909):
            m.beam(p.steel,(a[0],h,a[1]),(b[0],h,b[1]),.058 if a[0]==b[0] else .067)
    x=-10.729
    for z in (-2.205,1.189):
        for dx in (-.503,.503):
            m.box(p.iron,(x+dx,8.018,z),(.173,.337,2.394))
        m.box(p.lime,(x,8.661,z),(1.631,1.008,2.129))
        m.box(p.trim,(x,9.183,z),(1.708,.099,2.193))
        m.cyl(p.iron,(x,9.238,z),.627,.099,16)
        m.cyl(p.dark,(x,9.289,z),.541,.037,16)
        for i in range(6):
            a=tau*i/6
            m.beam(p.steel,(x+.102*cos(a),9.319,z+.102*sin(a)),(x+.46*cos(a),9.319,z+.46*sin(a)),.116,.03)
        m.cyl(p.trim,(x,9.351,z),.178,.097,12)
        for j in range(5):
            m.box(p.deep,(x-.826,8.356+j*.139,z),(.089,.078,1.834))
        m.box(p.steel,(x+.925,8.484,z+.431),(.625,.492,.743))
    # Downstand over the yard and paired junction boxes beside the landing.
    m.box(p.deep,(-1.248,7.966,4.043),(20.108,.239,.39))
    for x in (5.329,6.798):
        m.box(p.iron,(x,8.183,3.484),(1.231,.662,1.241))
        m.box(p.steel,(x,8.549,3.484),(1.304,.083,1.33))
        for j in range(4):
            m.box(p.trim,(x,7.992+.129*j,4.115),(1.051,.045,.089))


def build(m):
    p = _finishes(m)
    _foundation(m,p)
    _entry(m,p)
    _counter(m,p)
    _sort(m,p)
    _pickup(m,p)
    _couriers(m,p)
    _lockers(m,p)
    _sides(m,p)
    _rear(m,p)
    _porch(m,p)
    _gallery(m,p)
    _watch(m,p)
    _core(m,p)
    _roof(m,p)
