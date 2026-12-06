from math import ceil, cos, hypot, radians, sin
from random import Random


TITLE = "Дом на сваях Driftwood"
CATEGORY = "Жильё"


def build(m):
    rng = Random(1883)
    paint = [m.mat("Sea-glass clapboard " + str(i + 1), color, .79, finish="wood")
             for i, color in enumerate(("#77aba0", "#77aa9f", "#7bafa3"))]
    salt = m.mat("Salt white woodwork", "#e6dcc0", .72, finish="wood")
    storm = m.mat("Storm green shutters", "#497b72", .77, finish="wood")
    pine = m.mat("Oiled deck boards", "#ab8b68", .78, finish="wood")
    piles = m.mat("Sun-silvered piles", "#968575", .87, finish="wood")
    framing = m.mat("Creosote framing", "#655545", .86, finish="wood")
    shingles = [m.mat("Split cedar shake " + str(i + 1), color, .89, finish="wood")
                for i, color in enumerate(("#95745d", "#a07e66", "#9b795f", "#8f715e", "#a5856a"))]
    zinc = m.mat("Weathered galvanised steel", "#777d78", .52, .48)
    dark = m.mat("Deep blue-grey joinery", "#354e50", .71)
    glass = m.mat("Lower sash glass", "#587f83", .22, .21)
    sky = m.mat("Clerestory glass", "#8baca9", .22, .20)
    wind = m.mat("Sea-glass wind baffles", "#a5cbce", .19, .05, alpha=.28)
    red = m.mat("Persimmon enamel", "#ae5c43", .56)
    brass = m.mat("Salt-patinated brass", "#a48757", .40, .59)
    linen = m.mat("Unbleached canvas", "#e9dcb6", .94)
    saffron = m.mat("Sunwashed saffron canvas", "#d2a153", .91)
    opal = m.mat("Porcelain lantern glass", "#ffe1a0", .30, emission=.26)
    coral = m.mat("Coral surfboard resin", "#d57359", .38)
    foam = m.mat("Cream surfboard resin", "#e9d8ae", .40)

    # On a wall, u runs along the clapboards and positive d points outdoors.
    def face(x, z, tx, tz, angle):
        return x, z, tx, tz, angle

    def point(f, u, y, d):
        x, z, tx, tz, _ = f
        return x + u*tx + d*tz, y, z + u*tz - d*tx

    def trim(mat, f, u, y, d, w, h, depth):
        m.box(mat, point(f, u, y, d), (w, h, depth), f[4])

    def wall(f, a, b, low, high, openings=()):
        # Split the actual wall at the sill, jambs and head of each opening.
        levels = sorted({low, high, *(y for _, _, y0, y1 in openings for y in (y0, y1))})
        for bottom, top in zip(levels, levels[1:]):
            cuts = [(l, r) for l, r, y0, y1 in openings if y0 <= bottom and top <= y1]
            start = a
            for end, resume in sorted(cuts) + [(b, b)]:
                if end > start:
                    trim(dark, f, (start+end)/2, (top+bottom)/2, -.09, end-start, top-bottom, .18)
                    for j in range(int((bottom-low)/.193), ceil((top-low)/.193)):
                        y = low + j*.193
                        y0, y1 = max(bottom, y), min(top, y+.193)
                        if y1-y0 < .001:
                            continue
                        d0, d1 = (.049-.034*(h-y)/.193 for h in (y0, y1))
                        p = lambda u, h, d: point(f, u, h, d)
                        mat = paint[j % len(paint)]
                        m.quad(mat, p(start,y0,d0), p(start,y1,d1), p(end,y1,d1), p(end,y0,d0))
                        if abs(y0-y) < .001:
                            m.quad(mat, p(start,y0,.003), p(start,y0,d0), p(end,y0,d0), p(end,y0,.003))
                start = resume

    def window(f, a, b, low, high, lights):
        u, y, w, h = (a+b)/2, (low+high)/2, b-a, high-low
        transom = high - min(.39, h*.30)
        bay = w/lights
        for j in range(lights):
            center = a + (j+.5)*bay
            trim(glass, f, center, (transom+low)/2, -.103, bay-.045, transom-low, .043)
            trim(sky, f, center, (transom+high)/2, -.099, bay-.045, high-transom, .044)
        for i in range(lights+1):
            trim(dark, f, a+i*bay, y, -.061, .082, h+.02, .13)
        for v in (low, transom, high):
            trim(dark, f, u, v, -.046, w+.05, .067, .15)
        for jamb in (a, b):
            trim(salt, f, jamb, y, .032, .105, h+.13, .22)
        trim(salt, f, u, low-.015, .062, w+.24, .12, .29)
        trim(salt, f, u, high+.026, .035, w+.21, .14, .21)
        trim(zinc, f, u, high+.102, .067, w+.25, .026, .25)

    deck = 3.02
    left, right, front, rear = -3.90, 2.70, -2.80, 3.40
    notch, entry_z, walltop = .44, -2.12, 6.02
    frontwall = face(0, front, 1, 0, 0)
    entry = face(0, entry_z, 1, 0, 0)
    east, west = face(right, 0, 0, 1, -90), face(left, 0, 0, -1, 90)
    back = face(0, rear, -1, 0, 180)
    west_edge, east_edge, landing_edge = -5.06, 3.99, 5.38
    sea_edge, land_edge, landing_z = -4.71, 4.47, -3.08

    # The house and its galleries share a piled timber grillage. The central
    # front bay stays open for the boards and the rinse shower.
    xs = (-4.81, -.61, 3.75)
    zs = (-4.43, -.15, 4.21)
    for x, z in [(x, z) for x in xs for z in zs] + [(5.13, -4.43), (5.13, -3.26)]:
        m.cyl(piles, (x, 1.34, z), .225, 2.68, 13, .185)
        m.cyl(zinc, (x, 2.46, z), .205, .102, 13)
    for z in zs:
        end = landing_edge if z == zs[0] else east_edge
        m.box(framing, ((west_edge+end)/2,2.68,z), (end-west_edge,.32,.24))
    m.box(framing, ((east_edge-.36+landing_edge)/2,2.68,-3.26), (landing_edge-east_edge+.36,.32,.24))
    for i in range(13):
        x = west_edge+.16+i*(east_edge-west_edge-.32)/12
        m.box(framing, (x,2.85,(sea_edge+land_edge)/2), (.14,.21,land_edge-sea_edge))
    for x in (4.38,4.89,5.31):
        m.box(framing, (x,2.85,(sea_edge+landing_z)/2), (.14,.21,landing_z-sea_edge))
    for x in (xs[0],xs[-1]):
        for za,zb in zip(zs,zs[1:]):
            m.beam(piles,(x,.39,za),(x,2.53,zb),.15,.18)
            m.beam(framing,(x-.11,2.52,za),(x-.11,.47,zb),.13,.14)
    for xa,xb in zip(xs,xs[1:]):
        m.beam(piles,(xa,.45,zs[-1]),(xb,2.55,zs[-1]),.16,.19)
    for x, dx in ((xs[0],1),(xs[1],-1),(xs[1],1),(xs[-1],-1),(5.13,-1)):
        m.beam(piles,(x,1.80,zs[0]),(x+.95*dx,2.67,zs[0]),.16,.19)

    # Real spaced planks continue around three sides and under the front porch.
    count = 52
    for i in range(count):
        za = sea_edge+i*(land_edge-sea_edge)/count
        zb = sea_edge+(i+1)*(land_edge-sea_edge)/count
        spans = [(west_edge, east_edge, za, zb)]
        if za < landing_z:
            spans.append((east_edge, landing_edge, za, min(zb, landing_z)))
        for a,b,lo,hi in spans:
            m.box(pine, ((a+b)/2,deck-.046,(lo+hi)/2), (b-a,.092,hi-lo-.008))
    for a,b,z in ((west_edge,landing_edge,sea_edge),(west_edge,east_edge,land_edge),
                  (east_edge,landing_edge,landing_z)):
        m.box(piles, ((a+b)/2,deck-.128,z), (b-a+.04,.192,.088))
    for x,a,b in ((west_edge,sea_edge,land_edge),(east_edge,landing_z,land_edge),
                  (landing_edge,sea_edge,landing_z)):
        m.box(piles, (x,deck-.128,(a+b)/2), (.088,.192,b-a))

    # The stair rises along the east gallery and meets a full turning landing.
    steps, going = 17, .286
    rise = deck/steps
    toe = landing_z+(steps-1)*going
    stair_left, stair_right = 4.03, 5.36
    for i in range(steps-1):
        z, h = toe-(i+.5)*going, (i+1)*rise
        m.box(pine, ((stair_left+stair_right)/2,h-.044,z), (stair_right-stair_left,.088,going+.028))
    for x in (stair_left+.065,stair_right-.065):
        m.beam(framing,(x,.104,toe-.10),(x,deck-.135,landing_z-.024),.092,.218)
        for i in (0,5,10,15):
            m.box(piles,(x,(i+1)*rise+.425,toe-(i+.48)*going),(.098,.95,.10))
        for h, width, thick in ((.22,.048,.052),(.57,.050,.055),(.94,.105,.076)):
            m.beam(pine,(x,rise+h,toe-.48*going),(x,deck+h,landing_z-.48*going),width,thick)

    posts = set()

    def rail(points, glass_bays=()):
        for x,z in points:
            if (x,z) not in posts:
                m.box(piles,(x,deck+.48,z),(.105,1.06,.105))
                posts.add((x,z))
        for j,((x,z),(xx,zz)) in enumerate(zip(points,points[1:])):
            m.beam(pine,(x,deck+1.01,z),(xx,deck+1.01,zz),.132,.085)
            if j in glass_bays:
                dx,dz = xx-x,zz-z
                length = hypot(dx,dz)
                ux,uz = dx/length,dz/length
                a,b = (x+ux*.09,z+uz*.09),(xx-ux*.09,zz-uz*.09)
                m.quad(wind,(a[0],deck+.19,a[1]),(a[0],deck+.93,a[1]),
                       (b[0],deck+.93,b[1]),(b[0],deck+.19,b[1]))
                for t in (.067,length-.067):
                    for h in (.28,.84):
                        m.beam(zinc,(x+ux*(t-.047),deck+h,z+uz*(t-.047)),
                               (x+ux*(t+.047),deck+h,z+uz*(t+.047)),.053,.066)
            else:
                for h in (.24,.48,.72):
                    m.beam(piles,(x,deck+h,z),(xx,deck+h,zz),.045,.060)

    rail_w, rail_e, rail_outer = west_edge+.08, east_edge-.08, landing_edge-.09
    rail_front, rail_rear = sea_edge+.07, land_edge-.08
    rail([(x,rail_front) for x in (rail_w,-3.05,-1.04,1.04,3.10,rail_outer)], (0,1))
    rail([(rail_w,z) for z in (rail_front,-2.50,-.22,2.01,rail_rear)], (0,1))
    rail([(x,rail_rear) for x in (rail_w,-2.72,-.55,1.66,rail_e)])
    rail([(rail_e,z) for z in (rail_rear,2.47,.66,-1.06,landing_z+.07)])
    rail([(rail_outer,z) for z in (rail_front,landing_z+.04)])

    front_light = (-3.46,-.28,3.90,5.56)
    east_lights = [(-1.68,.03,3.96,5.48),(1.04,2.72,4.16,5.46)]
    west_lights = [(-2.87,-1.35,4.09,5.45),(-.22,1.48,3.97,5.45)]
    rear_lights = [(-2.04,-.30,4.05,5.46),(1.93,3.31,4.35,5.47)]
    front_door, back_door = (.99,2.13,deck,5.56), (.43,1.44,deck,5.30)
    wall(frontwall,left,notch,deck,walltop,(front_light,))
    wall(entry,notch,right,deck,walltop,(front_door,))
    wall(east,entry_z,rear,deck,walltop,east_lights)
    wall(west,-rear,-front,deck,walltop,west_lights)
    wall(back,-right,-left,deck,walltop,rear_lights+[back_door])
    wall(face(notch,0,0,1,-90),front,entry_z,deck,walltop)
    window(frontwall,*front_light,3)
    for f, windows in ((east,east_lights),(west,west_lights),(back,rear_lights)):
        for opening in windows:
            window(f,*opening,2)
    for x,z in ((left,front),(left,rear),(right,rear),(right,entry_z),(notch,front)):
        m.box(salt,(x,(deck+walltop)/2,z),(.125,walltop-deck,.125))
    m.box(salt,((notch+right)/2,5.94,(front+entry_z)/2),(right-notch+.07,.175,entry_z-front+.10))
    m.box(storm,((notch+right)/2,5.82,front),(right-notch+.08,.14,.164))
    m.box(salt,(right-.06,4.45,front+.05),(.142,2.86,.142))

    def door(f, bounds, mat):
        a,b,low,high = bounds
        u,w,h = (a+b)/2,b-a,high-low
        trim(mat,f,u,(low+high)/2,-.134,w-.075,h-.05,.075)
        for x in (a,b):
            trim(salt,f,x,(low+high)/2,-.012,.12,h+.08,.27)
        trim(salt,f,u,high+.022,.011,w+.20,.13,.26)
        trim(pine,f,u,low+.024,.037,w+.14,.048,.34)
        trim(sky,f,u,high-.48,-.076,w-.245,.72,.034)
        for x in (a+.105,u,b-.105):
            trim(mat,f,x,high-.48,-.044,.045,.78,.045)
        for y in (high-.88,high-.095):
            trim(mat,f,u,y,-.041,w-.125,.078,.050)
        trim(dark,f,b-.149,low+1.025,-.054,.078,.19,.075)
        trim(brass,f,b-.19,low+1.045,.003,.138,.049,.075)

    door(entry,front_door,red)
    door(back,back_door,storm)
    trim(dark,entry,.705,4.79,.084,.124,.236,.13)
    m.cyl(brass,point(entry,.705,4.92,.17),.148,.090,10,.065)
    m.cyl(opal,point(entry,.705,4.785,.17),.096,.18,10,.108)
    trim(storm,entry,2.435,4.69,.063,.323,.245,.097)
    m.sign("18",point(entry,2.435,4.69,.119),.248,.166)

    # Two slopes on each side carry individual, staggered cedar shakes. Each
    # shake has a raised butt, a tapered top face and a dark gap to its neighbour.
    ridge = -.60
    section = [(-4.37,5.98),(-3.17,7.92),(ridge,8.84),(1.97,7.92),(3.17,5.98)]
    eave_front,eave_rear = front-.42,rear+.42

    def roof_y(x):
        for (xa,ya),(xb,yb) in zip(section,section[1:]):
            if x <= xb+.0001:
                return ya+(yb-ya)*(x-xa)/(xb-xa)
        return section[-1][1]

    for side in (section[:3], list(reversed(section[2:]))):
        for (xa,ya),(xb,yb) in zip(side,side[1:]):
            m.profile(framing,[(xa,ya-.15),(xb,yb-.15),(xb,yb),(xa,ya)],eave_front,eave_rear)
            for z in (eave_front,eave_rear):
                m.beam(salt,(xa,ya-.077,z),(xb,yb-.077,z),.148,.145)
            courses = ceil(hypot(xb-xa,yb-ya)/.315)
            flip = xb < xa
            for row in range(courses):
                t0,t1 = row/courses,(row+1)/courses
                x0,x1 = xa+(xb-xa)*t0,xa+(xb-xa)*t1
                y0,y1 = ya+(yb-ya)*t0,ya+(yb-ya)*t1
                z = eave_front-.025
                while z < eave_rear+.022:
                    span = rng.uniform(.265,.455) * (.55 if z==eave_front-.025 and row%2 else 1)
                    end = min(z+span,eave_rear+.025)
                    if eave_rear+.025-end < .11:
                        end = eave_rear+.025
                    za,zb = z+.004,end-.004
                    lip = rng.uniform(.036,.054)
                    mat = rng.choice(shingles)
                    top = [(x0,y0+lip,za),(x0,y0+lip,zb),(x1,y1+.012,zb),(x1,y1+.012,za)]
                    butt = [(x0,y0+.003,za),(x0,y0+.003,zb),(x0,y0+lip,zb),(x0,y0+lip,za)]
                    m.quad(mat,*(top[::-1] if flip else top))
                    m.quad(mat,*(butt[::-1] if flip else butt))
                    z=end
    m.profile(shingles[2],[(ridge-.183,8.812),(ridge,8.903),(ridge+.183,8.812),
                           (ridge+.183,8.858),(ridge,8.959),(ridge-.183,8.858)],eave_front-.05,eave_rear+.05)

    # Loft windows occupy real holes in the front and back gables. The battens
    # stop against the verge or the sill and are visible from the ground.
    for f, z0, z1, sgn in ((frontwall,front,front+.16,1),(back,rear-.16,rear,-1)):
        a,b = ridge-.86,ridge+.86
        sill,head = 6.47,7.54
        splits = sorted({left,right,a,b,section[1][0],ridge,section[3][0]})
        for x0,x1 in zip(splits,splits[1:]):
            base = walltop
            if a <= x0 and x1 <= b:
                m.profile(paint[2],[(x0,base),(x1,base),(x1,sill),(x0,sill)],z0,z1)
                base=head
            m.profile(paint[2],[(x0,base),(x1,base),(x1,roof_y(x1)-.13),(x0,roof_y(x0)-.13)],z0,z1)
        for i in range(25):
            x = left+.15+i*(right-left-.30)/24
            top = roof_y(x)-.19
            for lo,hi in ([(walltop,sill),(head,top)] if a-.045<x<b+.045 else [(walltop,top)]):
                if hi>lo:
                    trim(paint[0],f,sgn*x,(lo+hi)/2,.024,.044,hi-lo,.049)
        ga,gb=sorted((sgn*a,sgn*b))
        window(f,ga,gb,sill,head,2)
        trim(salt,f,sgn*ridge,walltop+.013,.018,right-left+.065,.12,.166)

    # A shallow standing-seam lookout dormer faces the long side stair.
    dz0,dz1 = -1.14,1.04
    nose,heel = 2.72,.92
    dormer = face(nose,0,0,1,-90)
    eave, high = 8.01,8.37
    cheek = [(heel,roof_y(heel)-.05),(1.97,roof_y(1.97)-.05),
             (nose,roof_y(nose)-.05),(nose,eave),(heel,high)]
    for lo,hi in ((dz0,dz0+.10),(dz1-.10,dz1)):
        m.profile(storm,cheek,lo,hi)
    wm = (dz0+.13,dz1-.13,6.99,7.87)
    wall(dormer,dz0,dz1,roof_y(nose)-.04,eave,(wm,))
    window(dormer,*wm,3)
    deck_profile = [(heel-.11,high-.05),(nose+.22,eave-.102),(nose+.22,eave+.029),(heel-.11,high+.081)]
    m.profile(zinc,deck_profile,dz0-.16,dz1+.16)
    for z in (dz0-.12,dz0+.43,dz0+.98,dz0+1.53,dz1+.12):
        m.beam(zinc,(heel-.10,high+.081,z),(nose+.208,eave+.029,z),.036,.047)
    m.box(salt,(nose+.172,eave-.045,(dz0+dz1)/2),(.119,.119,dz1-dz0+.35))
    pipe_x,pipe_z = -1.54,2.40
    pipe_base=roof_y(pipe_x)
    m.cyl(zinc,(pipe_x,pipe_base+.43,pipe_z),.117,1.09,16)
    m.cyl(dark,(pipe_x,pipe_base+.978,pipe_z),.138,.16,16)
    m.cyl(zinc,(pipe_x,pipe_base+1.087,pipe_z),.217,.092,16,.129)

    # Retractable striped sailcloth, roller, folding arms and a soft valance.
    aw0,aw1 = -3.86,.135
    folds = [(front-.10,5.83),(front-.67,5.60),(front-1.22,5.47),(front-1.69,5.39)]
    for j in range(9):
        a,b = aw0+(aw1-aw0)*j/9,aw0+(aw1-aw0)*(j+1)/9
        mat = linen if j%2==0 else saffron
        for (za,ya),(zb,yb) in zip(folds,folds[1:]):
            cloth=[(a,ya,za),(b,ya,za),(b,yb,zb),(a,yb,zb)]
            m.quad(mat,*cloth)
            m.quad(mat,*[(x,y-.012,z) for x,y,z in reversed(cloth)])
        z,y = folds[-1]
        m.profile(mat,[(a,y+.005),(b,y+.005),(b,y-.125),(b-(b-a)*.22,y-.174),
                       (a+(b-a)*.22,y-.174),(a,y-.125)],z-.016,z+.014)
    for x in (aw0+.13,aw1-.13):
        m.beam(zinc,(x,5.61,front-.077),(x,5.35,front-.82),.056,.065)
        m.beam(zinc,(x,5.35,front-.82),(x,5.35,folds[-1][0]),.052,.057)
    m.beam(salt,(aw0-.07,5.83,folds[0][0]),(aw1+.07,5.83,folds[0][0]),.10,.10)

    def seat(x,z,angle):
        a=radians(angle)
        def q(u,y,v):
            return x+u*cos(a)+v*sin(a),deck+y,z-u*sin(a)+v*cos(a)
        for u in (-.31,.31):
            m.beam(pine,q(u,.023,-.34),q(u,.95,.35),.059,.063)
            m.beam(pine,q(u,.025,.40),q(u,.45,-.245),.055,.058)
        for j in range(5):
            u,v=-.272+j*.109,-.272+(j+1)*.109
            for (h0,d0),(h1,d1) in zip([(.44,-.245),(.327,.04)],[(.327,.04),(.89,.326)]):
                cloth=[q(u,h0,d0),q(u,h1,d1),q(v,h1,d1),q(v,h0,d0)]
                m.quad(linen if j%2==0 else saffron,*cloth)
                m.quad(linen if j%2==0 else saffron,*reversed(cloth))
        m.beam(pine,q(-.34,.922,.339),q(.34,.922,.339),.061,.059)
    seat(-3.13,-3.56,-13)
    seat(-1.45,-3.55,12)
    m.cyl(pine,(-2.30,deck+.432,-3.65),.253,.052,16)
    for dx,dz in ((-.16,-.09),(.16,-.09),(0,.17)):
        m.beam(framing,(-2.30+dx,deck+.012,-3.65+dz),(-2.30+dx*.7,deck+.407,-3.65+dz*.7),.045)

    # The undercroft has a cedar rinse stall and a rack for two glassed boards.
    for x in (-3.70,-2.43):
        m.box(framing,(x,1.10,-3.38),(.086,2.20,.092))
    for i in range(10):
        x=-3.66+i*.133
        m.box(pine,(x,1.11,-3.44),(.119,2.06,.072))
    for i in range(6):
        m.box(pine,(-3.73,.91,-3.52-i*.14),(.080,1.64,.125))
    for y in (.31,1.47):
        m.box(framing,(-3.671,y,-3.85),(.065,.082,.86))
    m.box(framing,(-3.674,.89,-4.23),(.083,1.78,.082))
    for i in range(9):
        m.box(piles,(-3.63+i*.138,.045,-3.89),(.121,.09,.92))
    m.cyl(brass,(-2.95,1.085,-3.53),.028,2.04,10)
    m.beam(brass,(-2.95,2.096,-3.53),(-2.95,2.17,-3.84),.048)
    m.cyl(zinc,(-2.95,2.139,-3.84),.114,.061,14,.061)
    m.box(brass,(-2.95,1.06,-3.59),(.16,.047,.09))
    # A folded towel hangs over the return beside the entrance.
    m.beam(brass,(-3.82,1.51,-3.87),(-3.82,1.51,-4.18),.034)
    for x,h in ((-3.849,.54),(-3.798,.38)):
        m.box(linen,(x,1.51-h/2,-4.025),(.027,h,.253))
        m.box(storm,(x-.010,1.51-h+.063,-4.025),(.020,.037,.254))

    for x in (.46,2.36):
        m.box(framing,(x,.75,-3.76),(.085,1.50,.085))
        m.box(pine,(x,.102,-3.96),(.129,.13,.60))
    for y,z in ((.212,-4.00),(1.34,-3.81)):
        m.beam(pine,(.39,y,z),(2.44,y,z),.12,.104)
    for x in (.63,1.39,2.18):
        m.beam(piles,(x,1.35,-3.80),(x,1.41,-4.07),.054,.065)

    def board(x, height, lean, base, stripe):
        outline = [(0,.072),(.066,.147),(.21,.230),(.39,.283),(.60,.297),
                   (.74,.269),(.86,.202),(.94,.122),(.985,.042),(1,.008)]
        us = (-1,-.80,-.065,.065,.80,1)
        def vertex(t, width, u, side):
            curve=.032*(1-u*u)*(.32+sin(t*3.14159)*.68)
            return (x+lean*t+u*width,.27+t*height,
                    -4.085+t*.305+.058*(2*t-1)**2+side*(.014+curve))
        for (ta,wa),(tb,wb) in zip(outline,outline[1:]):
            for j,(u,v) in enumerate(zip(us,us[1:])):
                mat = stripe if j==2 else base
                for side in (-1,1):
                    quad = [vertex(ta,wa,u,side),vertex(tb,wb,u,side),
                            vertex(tb,wb,v,side),vertex(ta,wa,v,side)]
                    m.quad(mat,*(quad if side<0 else quad[::-1]))
            for u in (-1,1):
                quad=[vertex(ta,wa,u,-1),vertex(ta,wa,u,1),vertex(tb,wb,u,1),vertex(tb,wb,u,-1)]
                m.quad(base,*(quad if u<0 else quad[::-1]))
        for t,w in (outline[0],outline[-1]):
            for u,v in zip(us,us[1:]):
                cap = [vertex(t,w,u,-1),vertex(t,w,v,-1),vertex(t,w,v,1),vertex(t,w,u,1)]
                m.quad(base,*(cap if t==0 else cap[::-1]))
    board(.89,2.13,.18,foam,storm)
    board(1.80,1.86,-.13,coral,foam)
