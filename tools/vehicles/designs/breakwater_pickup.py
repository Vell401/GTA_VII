"""Breakwater Pickup, a single-cab harbor truck with a pressed-steel cargo box."""
from math import cos, exp, pi, sin, sqrt

from coachwork import end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, clamp, divisions, lerp, parametric, samples, smooth


BED_FRONT, BED_BACK, BED_OPEN = .487, 2.467, .818
BED_FLOOR = .688
REAR_AXLE, TUB_HALF = 1.565, .515
FLOOR_ENAMEL = "#925044"

SPEC = dict(
    id="breakwater_pickup", name="Breakwater Pickup", category="pickup",
    length=5.38, width=1.996, height=1.823, radius=.368, tire=.232,
    axles=(-1.651, REAR_AXLE), track=1.708, clearance=.291, arch_radius=.430,
    paint="#ad483e", accent="#dfc291", trim="#927b64",
    rim=(6, .570, "steel"), rim_color="#cbc4b1",
    seats=(-.137,), doors=(-1.070, .196), pillars=(), side_glass_end=.125,
    windshield_end=-.702, rear_glass_start=.213,
    front_plate_y=.666, rear_plate_y=.635, plate_text="BRK674",
    body=[
        (-2.572,.936,1.083,1.110),(-2.506,.964,1.123,1.149),
        (-2.285,.983,1.146,1.179),(-1.651,.998,1.169,1.206),
        (-1.111,.981,1.184,1.217),(-.658,.979,1.188,1.218),
        (.238,.979,1.180,1.211),(.352,.976,1.183,1.205),
        (.382,.955,1.172,1.185),(.402,.955,1.172,1.185),
        (.434,.987,1.190,1.214),(.513,.993,1.191,1.215),
        (1.020,.987,1.193,1.217),(REAR_AXLE,.998,1.199,1.226),
        (2.202,.990,1.195,1.223),(2.458,.983,1.189,1.217),
        (2.579,.964,1.179,1.210),
    ],
    cabin=[
        (-1.111,1.188,1.203,.907,.902),
        (-.992,1.187,1.385,.920,.888),
        (-.808,1.188,1.657,.923,.862),
        (-.702,1.188,1.769,.924,.841),
        (-.580,1.187,1.814,.922,.833),
        (-.361,1.186,1.823,.921,.831),
        (.110,1.187,1.814,.924,.838),
        (.213,1.188,1.787,.924,.845),
        (.259,1.188,1.647,.925,.857),
        (.308,1.186,1.365,.926,.893),
        (.342,1.186,1.201,.924,.918),
    ],
    deck_open=[(.377,.407,.866), (BED_FRONT,BED_BACK,BED_OPEN)],
)


def flank(z, t):
    shoulder = .035 * exp(-((t - .72) / .12) ** 2)
    hollow = .043 * exp(-((t - .44) / .16) ** 2)
    draw = smooth(-2.54,-2.36,z) * (1 - smooth(2.42,2.565,z))
    wheel = min(abs(z - axle) for axle in SPEC["axles"])
    blister = .018 * (1 - smooth(.34,.73,wheel)) * smooth(.32,.68,t)
    return draw * (shoulder - hollow + blister)


def _rect(w, h, corner):
    return [(-w+corner,-h),(w-corner,-h),(w,-h+corner),(w,h-corner),
            (w-corner,h),(-w+corner,h),(-w,h-corner),(-w,-h+corner)]


def _tub_extent(z):
    q = min(1.0, abs(z - REAR_AXLE) / TUB_HALF)
    return sqrt(max(0, 1 - q ** 2))


def _floor_edge(z):
    return .808 - .231 * _tub_extent(z)


def _floor_y(z):
    return BED_FLOOR + .006 * (BED_BACK - z) / (BED_BACK - BED_FRONT)


TUB_SECTION = Profile([
    (0,0,0),(.07,.035,.032),(.14,.075,.106),(.30,.105,.540),
    (.44,.173,.810),(.56,.284,.957),(.72,.493,1),(.89,.785,.998),(1,1,.985),
])
TUB_STATIONS = [REAR_AXLE - TUB_HALF * cos(pi * i / 22) for i in range(23)]


def _cargo_floor(g):
    # All nine crowns are formed into the same sheet. At the wheels the floor
    # terminates at the flange of the tub, leaving the full centre aisle flat.
    xs = [(-.808,0),(-.560,0)]
    for lane in range(-4, 5):
        x = lane * .127
        xs.extend((x + offset, rise) for offset, rise in
                  ((-.043,0),(-.034,.006),(-.025,.016),(.025,.016),(.034,.006),(.043,0)))
    xs.extend(((.560,0),(.808,0)))
    zs = divisions([BED_FRONT,BED_FRONT+.035,BED_FRONT+.095,*TUB_STATIONS,
                    BED_BACK-.095,BED_BACK-.035,BED_BACK], .32)
    last = None
    for z in zs:
        edge = _floor_edge(z)
        end_roll = smooth(BED_FRONT,BED_FRONT+.095,z) * (1-smooth(BED_BACK-.095,BED_BACK,z))
        row = []
        for x, rise in xs:
            x = clamp(x, -edge, edge)
            row.append((x, _floor_y(z) + rise * end_roll, g.deck_point(z, x)[2]))
        if last:
            for i in range(len(row)-1):
                g.quad(FLOOR_ENAMEL, last[i], row[i], row[i+1], last[i+1], (0,1,0))
        last = row
    # Three stainless wear strips are fastened to corrugation crowns.
    for x in (-.381,0,.381):
        start, end = BED_FRONT+.133, BED_BACK-.133
        for z0, z1 in zip((start,start+.025,end-.025), (start+.025,end-.025,end)):
            w0 = .006 if z0 == start else .015
            w1 = .006 if z1 == end else .015
            g.quad("metal", (x-w0,_floor_y(z0)+.018,z0),(x+w0,_floor_y(z0)+.018,z0),
                   (x+w1,_floor_y(z1)+.018,z1),(x-w1,_floor_y(z1)+.018,z1),(0,1,0))
        for z in (start+.052,REAR_AXLE,end-.052):
            y = _floor_y(z)+.018
            g.cylinder("dark",(x,y-.001,z),(x,y+.0015,z),.006,8)


def _wheelhouse(g, side):
    def skin(z, t):
        extent = _tub_extent(z)
        foot = _floor_edge(z)
        lateral, rise = TUB_SECTION(t)
        x = lerp(foot,.811,lateral)
        return side*x, _floor_y(z) + .266 * rise * extent ** .80, g.deck_point(z,x)[2]
    parametric(g,"paint",TUB_STATIONS,TUB_SECTION.z,skin,(-side,.75,0))


def _bed_wall(g, z, v, side, gap=0):
    top = g.deck_point(z, side*BED_OPEN)
    lower = _floor_y(z)
    x = .789 + .019*(1-smooth(0,.15,v)) + .029*smooth(.67,1,v)
    # A shallow box section reinforces the upper wall. Each vertical draw
    # finishes before the toe and the rolled upper rail.
    x -= .010 * exp(-((v-.67)/.074)**2)
    bead = max(1 - smooth(.028,.081,abs(z-c)) for c in (.727,1.011,2.103,2.322))
    x -= .022 * bead * smooth(.09,.24,v) * (1-smooth(.61,.76,v))
    return side * (x-gap), lerp(lower,top[1],v), top[2]


def _bed_rail(g, side):
    zs = divisions([BED_FRONT,BED_FRONT+.06,1.01,REAR_AXLE,2.22,BED_BACK-.07,BED_BACK],.24)
    last = None
    for z in zs:
        outer = .94 * g.body(z)[0]
        section = ((BED_OPEN-.004,-.026),(BED_OPEN-.006,.003),
                   (BED_OPEN+.007,.018),(BED_OPEN+.026,.022),
                   (outer-.020,.019),(outer-.005,.009),(outer+.001,-.008))
        row = [g.deck_point(z,side*x,dy) for x,dy in section]
        if last:
            for j, toward in enumerate(((-side,.05,0),(-side,.7,0),(0,1,0),
                                         (0,1,0),(side,.8,0),(side,.15,0))):
                g.quad("paint", last[j],row[j],row[j+1],last[j+1],toward)
        last = row
    for z in (.646,1.378,2.294):
        x = .866
        def rail(u, v, gap):
            return g.deck_point(z+u,side*(x+v),.023+gap)
        for mat,w,h,c,gap in (("metal",.049,.021,.005,.0015),
                               ("dark",.040,.014,.004,.003)):
            patch(g,mat,_rect(w,h,c),rail,gap,(0,1,0))
    for z in (.673,2.321):
        x,y,zz = _bed_wall(g,z,.700,side,.005)
        g.box("metal",(x,y,zz),(.015,.070,.104),.006)
        pts = [(x-side*.008,y+.017,zz-.034),(x-side*.025,y+.027,zz-.034),
               (x-side*.057,y+.025,zz-.023),(x-side*.069,y+.007,zz),
               (x-side*.057,y-.012,zz+.022),(x-side*.022,y-.013,zz+.035),
               (x-side*.008,y-.004,zz+.035)]
        for a,b in zip(pts,pts[1:]):
            g.beam("metal",a,b,.0075)


def _bed_end(g, z, normal):
    def skin(x, v):
        top = g.deck_point(z,x)
        center = min(abs(x-c) for c in (-.63,-.315,0,.315,.63))
        press = (1-smooth(.043,.079,center))*smooth(.08,.22,v)*(1-smooth(.67,.84,v))
        rolled = .013 * exp(-((v-.885)/.053)**2)
        # Both headboard and inner tailgate face the cargo.
        return x, lerp(_floor_y(z),top[1],v), top[2] + normal*(.020*press+rolled)
    xs = [-BED_OPEN,-.808,.808,BED_OPEN]
    for c in (-.63,-.315,0,.315,.63):
        xs.extend(c+d for d in (-.081,-.060,-.042,0,.042,.060,.081))
    parametric(g,"paint",sorted(xs),[0,.08,.15,.22,.46,.67,.75,.84,.885,.935,1],
               skin,(0,0,normal))


def _cargo_box(g):
    _cargo_floor(g)
    _bed_end(g,BED_FRONT,1)
    _bed_end(g,BED_BACK,-1)
    for side in (-1,1):
        keys = [BED_FRONT,BED_BACK,REAR_AXLE]
        for c in (.727,1.011,2.103,2.322):
            keys.extend(c+d for d in (-.082,-.055,-.026,.026,.055,.082))
        parametric(g,"paint",divisions(keys,.28),[0,.09,.16,.24,.46,.61,.67,.73,.79,.9,1],
                   lambda z,v: _bed_wall(g,z,v,side),(-side,0,0))
        _wheelhouse(g,side)
        _bed_rail(g,side)
    # The cab and the front wall of the cargo box stand on separate mounts.
    for z, facing in ((.377,1),(.407,-1)):
        for x0,x1 in zip((-.869,-.60,-.28,0,.28,.60),(-.60,-.28,0,.28,.60,.869)):
            a,b = g.deck_point(z,x0),g.deck_point(z,x1)
            g.quad("paint",a,b,(x1,1.01,z),(x0,1.01,z),(0,0,facing))
    g.quad("dark",(-.869,1.01,.377),(.869,1.01,.377),(.869,1.01,.407),
           (-.869,1.01,.407),(0,1,0))


def _hood(g):
    start,end = -2.501,-1.248
    def point(z,u):
        half = lerp(.703,.763,smooth(start,end,z))
        f = smooth(start,start+.105,z)*(1-smooth(end-.100,end,z))
        broad = .034*(1-smooth(.48,.75,abs(u)))
        fold = .012*exp(-((abs(u)-.80)/.075)**2)
        return g.deck_point(z,u*half,.004 + f*(broad+fold))
    us = [-1,-.925,-.86,-.80,-.74,-.64,-.49,-.25,0,.25,.49,.64,.74,.80,.86,.925,1]
    zs = divisions([start,start+.055,start+.105,-1.72,end-.100,end-.045,end],.27)
    parametric(g,"paint",zs,us,point,(0,1,0))
    def deck(z,x,d):
        return g.deck_point(z,x,d)
    for side in (-1,1):
        outline = [(z,side*lerp(.703,.763,smooth(start,end,z))) for z in zs]
        stripe(g,"dark",outline,.008,deck,.005,(0,1,0))
        # Cowl ventilator combs sit on the apron below the windscreen.
        for i in range(9):
            x = side*(.187+i*.059)
            outline = [(-1.212,x-.010),(-1.220,x+.009),(-1.157,x+.011),(-1.151,x-.008)]
            patch(g,"dark",outline,deck,.004,(0,1,0))
    for z,w in ((start,.703),(end,.763)):
        stripe(g,"dark",[(z,-w),(z,w)],.007,deck,.006,(0,1,0))


def _sliding_glass(g):
    for u in (-.333,.333):
        last = None
        for z in divisions([.222,.259,.308,.333],.045):
            a,b = g.cabin_top(z,u-.013),g.cabin_top(z,u+.013)
            row = [(p[0],p[1]+.002,p[2]+.006) for p in (a,b)]
            if last:
                g.quad("dark",*last,row[1],row[0],(0,.1,1))
            last=row


def _impact_bar(g, end):
    # A bent channel returns around the fender corners. The rear channel
    # expands rearward into step treads on either side of the plate recess.
    zbase = g.front if end < 0 else g.rear
    def bend(x):
        return zbase + end*(.065 - .047*(x/.895)**2)
    def height(x):
        if end < 0:
            return .571 + .034*smooth(.38,.89,x)
        return .539 + .099*smooth(.192,.375,x)
    for side in (-1,1):
        path = [(x,bend(x),.105*x/.895,1.0) for x in
                (0,.18,.22,.28,.36,.48,.66,.82,.895)]
        for angle in (.25,.51,.79,1.07,1.34,pi/2):
            path.append((.895+.068*sin(angle),bend(.895)-end*.068*(1-cos(angle)),
                         sin(angle),cos(angle)))
        for run in (.075,.170):
            path.append((.963,bend(.895)-end*(.068+run),1,0))
        rearward = -.122 if end > 0 else -.074
        section = [(rearward,-.002),(.003,0),(.030,-.014),(.045,-.038),
                   (.047,-.094),(.031,-.127),(.002,-.141),(-.070,-.135)]
        last = None
        for x,z,nx,nz in path:
            y = height(x)
            row = [(side*(x+d*nx),y+dy,z+end*d*nz) for d,dy in section]
            if last:
                for j,up in enumerate((1,.78,.45,.05,-.46,-.84,-1)):
                    normal = (side*nx*(1-abs(up)),up,end*nz*(1-abs(up)))
                    g.quad("chrome" if j < 6 else "metal",
                           last[j],row[j],row[j+1],last[j+1],normal)
            last=row
        for i in range(1,len(last)-1):
            g.tri("metal",last[0],last[i],last[i+1],(0,0,-end))
        if end < 0:
            g.box("rubber",(side*.437,.558,g.front-.062),(.083,.205,.105),.018)
        else:
            def step(u,v,d):
                x = .590+u
                return side*x,height(x)+.004+d,bend(x)+v
            patch(g,"rubber",_rect(.222,.039,.013),step,.002,(0,1,0))
            for v in (-.023,0,.023):
                stripe(g,"carbon",[(-.199,v),(.199,v)],.008,step,.005,(0,1,0))


def _headlamp(g, side, cx):
    cy = .955
    end_inset(g,-1,side,cx,cy,_rect(.081,.068,.009),
              [(.982,.970,.042,"metal"),(.938,.918,.047,"chrome"),
               (.868,.840,.034,"dark"),(.827,.794,.047,"chrome")],
              "#a2afb0",base_gap=.026)
    face = end_surface(g,-1,side)
    us = (-1,-.77,-.59,-.40,-.22,0,.22,.40,.59,.77,1)
    vs = (-1,-.72,-.18,.37,.71,1)
    for j,(u0,u1) in enumerate(zip(us,us[1:])):
        for k,(v0,v1) in enumerate(zip(vs,vs[1:])):
            def lens(u,v):
                crown = (1-u*u)*(1-v*v)
                flute = .0027 * (1 if us.index(u)%2 else 0)
                return face(cx+.066*u*(1-.055*v**4),cy+.052*v,
                            .048 + crown*(.009+flute))
            if k in (0,4):
                mat = "#b1c0c2"
            elif k == 1 and j in (0,1,8,9):
                mat = "#9caeb3"
            else:
                mat = "lamp" if j%3 != 1 else "#d7e1df"
            g.quad(mat,lens(u0,v0),lens(u1,v0),lens(u1,v1),lens(u0,v1),(0,0,-1))


def _front(g):
    fore, face = (0,0,-1),end_surface(g,-1)
    end_inset(g,-1,1,0,.912,_rect(.912,.155,.026),
              [(.994,.958,.025,"chrome"),(.982,.885,.035,"chrome"),
               (.965,.819,.019,"metal"),(.957,.790,.015,"dark")],
              "dark",base_gap=.005,max_step=.18)
    end_inset(g,-1,1,0,.913,_rect(.516,.121,.011),
              [(.986,.938,.035,"metal"),(.960,.854,.038,"chrome"),
               (.946,.782,.019,"dark")],"dark",base_gap=.017,max_step=.18)
    for x in (-.397,-.238,-.079,.079,.238,.397):
        patch(g,"metal",[(x-.005,.817),(x+.005,.817),(x+.005,1.012),(x-.005,1.012)],
              face,.032,fore)
    for y in (.831,.885,.940,.994):
        last = None
        for x in samples(-.489,.489,.16):
            row = [face(x,y+dy,gap) for dy,gap in
                   ((-.016,.024),(-.006,.049),(.004,.050),(.010,.033))]
            if last:
                for j,mat in enumerate(("dark","chrome","metal")):
                    g.quad(mat,last[j],row[j],row[j+1],last[j+1],(0,.35*j-.2,-1))
            last=row
    # Cast pennant on the bar intersection.
    emblem = [(-.051,.004),(-.015,.031),(.058,.024),(.026,-.008),(-.011,-.030)]
    end_inset(g,-1,1,0,.910,emblem,[(.94,.88,.060,"chrome"),(.75,.65,.062,"accent")],
              "paint",base_gap=.049)
    for side in (-1,1):
        face_side = end_surface(g,-1,side)
        end_inset(g,-1,side,.720,.954,_rect(.186,.095,.013),
                  [(.987,.96,.030,"metal"),(.966,.88,.037,"chrome"),
                   (.940,.822,.024,"dark")],"dark",base_gap=.018)
        for cx in (.631,.809):
            _headlamp(g,side,cx)
        end_inset(g,-1,side,.730,.815,_rect(.145,.026,.008),
                  [(.980,.90,.034,"chrome"),(.932,.782,.036,"dark"),
                   (.908,.710,.043,"amber")],"amber",base_gap=.020)
        for x in (.619,.666,.713,.760,.807,.843):
            stripe(g,"#d68132",[(x,.804),(x,.826)],.004,face_side,.045,fore)
    _impact_bar(g,-1)


def _side_detail(g, side):
    outward,face = (side,0,0),side_surface(g,side)
    # An outward-drawn bedside pressing rises around the rear wheel and
    # feathers into the vertical end pillars.
    def pressing(z, v):
        dz = abs(z-REAR_AXLE)/.618
        bottom = .539 + .304*max(0,1-dz*dz)**.82
        y = lerp(bottom,.900+.008*smooth(.7,2.3,z),v)
        fade = smooth(.471,.551,z)*(1-smooth(2.402,2.491,z))
        height = .030*smooth(0,.23,v)*(1-smooth(.70,1,v))
        return face(z,y,.002+fade*height)
    zs = divisions([.471,.510,.551,REAR_AXLE-.618,REAR_AXLE-.53,REAR_AXLE-.40,
                    REAR_AXLE-.22,REAR_AXLE,REAR_AXLE+.22,REAR_AXLE+.4,
                    REAR_AXLE+.53,REAR_AXLE+.618,2.402,2.446,2.491],.19)
    parametric(g,"paint",zs,[0,.09,.19,.23,.47,.70,.84,.945,1],pressing,outward)
    # Bright aluminum moulding contains a warm enamel insert; gaps follow the
    # shut lines of both doors and the joint at the back of the cab.
    for start,end in ((-2.484,-1.077),(-1.059,.188),(.205,.366),(.435,2.466)):
        last=None
        for z in samples(start,end,.118):
            edge = min(smooth(-2.484,-2.315,z),1-smooth(2.324,2.466,z))
            y = .947 + .015*smooth(.73,2.44,z)
            scale = .39 + .61*edge
            row = [face(z,y+dy*scale,d) for dy,d in
                   ((-.034,.005),(-.029,.014),(-.020,.015),(.018,.014),(.026,.015),(.032,.004))]
            if last:
                for j,mat in enumerate(("dark","metal","accent","chrome","metal")):
                    g.quad(mat,last[j],row[j],row[j+1],last[j+1],outward)
            last=row
    stripe(g,"dark",[(.391,.304),(.391,.64),(.391,.94),(.391,1.177)],
           .016,face,.007,outward)
    stripe(g,"metal",[(-1.018,.369),(-.923,.359),(.104,.359),(.159,.375)],
           .017,face,.009,outward)
    for z,cy,mat in ((-2.345,.839,"amber"),(2.381,.820,"brake")):
        for mat_,w,h,gap in (("dark",.073,.029,.005),("metal",.068,.025,.010),(mat,.058,.018,.014)):
            patch(g,mat_,[(z+u,cy+v) for u,v in _rect(w,h,.007)],face,gap,outward)
    # Quarter-window divider and the braced mirror mount of the upright cab.
    last=None
    for t in (0,.19,.43,.70,.94):
        z=lerp(-.717,-.628,t)
        row=[g.cabin_side(z+d,t,side,.005) for d in (-.010,.010)]
        if last:
            g.quad("metal",*last,row[1],row[0],outward)
        last=row
    mz = lerp(g.cowl,g.header,.63)
    mount = g.cabin_side(mz+.076,.105,side)
    mx = max(SPEC["width"]*.5+.040,abs(mount[0])+.140)
    g.beam("metal",face(-.852,1.077,.007),
           (side*(mx-.040),mount[1]+.021,mz-.015),.008)
    if side < 0:
        loop = [(z+.817,y+.841) for z,y in _rect(.083,.063,.013)]
        stripe(g,"dark",loop,.008,face,.031,outward,closed=True)
        stripe(g,"metal",[(.870,.844),(.883,.844)],.006,face,.034,outward)
    # Flexible rear apron, riveted to the frame behind the tyre.
    g.box("rubber",(side*.853,.354,2.071),(.218,.330,.021),.008)
    g.box("metal",(side*.853,.208,2.086),(.197,.017,.014),.004)


_LETTERS = {
    "B": [[(0,0),(0,1),(.64,1),(.84,.84),(.84,.69),(.64,.53),(0,.53)],
          [(.58,.53),(.90,.39),(.90,.17),(.65,0),(0,0)]],
    "R": [[(0,0),(0,1),(.65,1),(.89,.84),(.89,.68),(.62,.53),(0,.53)],
          [(.43,.53),(.97,0)]],
    "E": [[(.94,1),(0,1),(0,0),(.98,0)],[(0,.52),(.74,.52)]],
    "A": [[(0,0),(.41,1),(.57,1),(1,0)],[(.20,.42),(.76,.42)]],
    "K": [[(0,1),(0,0)],[(.90,1),(.08,.47)],[(.40,.64),(.98,0)]],
    "W": [[(0,1),(.18,0),(.37,0),(.53,.58),(.69,0),(.86,0),(1,1)]],
    "T": [[(0,1),(1,1)],[(.50,1),(.50,0)]],
}


def _tail(g):
    aft,face = (0,0,1),end_surface(g,1)
    gate = [(-.785,-.180),(-.770,-.216),(-.715,-.232),(.715,-.232),
            (.770,-.216),(.785,-.180),(.785,.175),(.769,.214),
            (.680,.226),(.38,.238),(0,.241),(-.38,.238),(-.680,.226),
            (-.769,.214),(-.785,.175)]
    end_inset(g,1,1,0,.961,gate,[(.991,.977,.011,"dark"),(.978,.951,.034,"dark"),
              (.967,.923,.048,"paint"),(.930,.849,.052,"paint"),(.890,.765,.033,"paint")],
              "paint",base_gap=.003,max_step=.17)
    end_inset(g,1,1,0,.945,_rect(.659,.100,.039),
              [(.991,.88,.049,"paint"),(.968,.73,.053,"paint"),(.938,.58,.036,"paint")],
              "paint",base_gap=.036,max_step=.17)
    legend = "BREAKWATER"
    for i,letter in enumerate(legend):
        x = -.489+i*.102
        for stroke in _LETTERS[letter]:
            xy = [(x+.066*u,.908+.074*v) for u,v in stroke]
            stripe(g,"#723b32",xy,.014,face,.039,aft)
            stripe(g,"accent",xy,.010,face,.043,aft)
    g.box("dark",face(0,1.103,.052),(.198,.065,.019),.012)
    g.box("chrome",face(0,1.113,.065),(.132,.025,.020),.006)
    for side in (-1,1):
        sf=end_surface(g,1,side)
        tower = _rect(.073,.181,.019)
        end_inset(g,1,side,.866,.975,tower,[(.966,.98,.020,"dark"),
                  (.902,.954,.034,"chrome"),(.813,.912,.038,"dark"),
                  (.765,.878,.044,"#75242a")],"#78252c",base_gap=.004)
        for cy,hh,mat in ((1.046,.072,"brake"),(.941,.023,"brake"),(.869,.033,"reverse_lens")):
            end_inset(g,1,side,.866,cy,_rect(.053,hh,.008),
                      [(.97,.98,.049,"#633235"),(.88,.884,.057,mat)],
                      mat,base_gap=.044)
            if mat == "brake":
                for frac in (-.54,.06,.61):
                    stripe(g,"#973039",[(.823,cy+frac*hh),(.909,cy+frac*hh)],
                           .004,sf,.058,aft)
        # Two over-centre catches bridge the gate to fixed corner posts.
        catch = [(.715,1.064),(.727,1.100),(.786,1.108),(.796,1.078),(.751,1.055)]
        patch(g,"metal",catch,sf,.058,aft)
        g.cylinder("dark",sf(.728,1.084,.055),sf(.728,1.084,.067),.010,8)
        g.beam("chrome",sf(.746,1.081,.068),sf(.786,1.100,.067),.008)
        for x in (.512,.624):
            leaf = [(x-.026,.689),(x+.024,.689),(x+.022,.778),(x-.024,.779)]
            patch(g,"metal",leaf,sf,.050,aft)
            g.cylinder("dark",sf(x,.764,.050),sf(x,.764,.057),.008,8)
        for x0,x1,mat in ((.481,.535,"metal"),(.541,.597,"chrome"),(.603,.656,"metal")):
            g.cylinder(mat,sf(x0,.733,.060),sf(x1,.733,.060),.019,12)
    _impact_bar(g,1)
    # Square receiver, with an open, rolled mouth and the recessed cross-pin.
    hitch_y, rear_z = .344,g.rear+.094
    for x,y,w,h in ((-.039,0,.010,.079),(.039,0,.010,.079),(0,.037,.070,.010),(0,-.037,.070,.010)):
        g.box("dark",(x,hitch_y+y,rear_z-.080),(w,h,.161),.0025)
    g.box("carbon",(0,hitch_y,rear_z-.135),(.073,.072,.020))
    for side in (-1,1):
        g.beam("dark",(side*.041,hitch_y,rear_z-.131),
               (side*.396,.408,g.rear-.154),.026)


def detail(g):
    _cargo_box(g)
    _hood(g)
    _sliding_glass(g)
    _front(g)
    for side in (-1,1):
        _side_detail(g,side)
    _tail(g)
