"""Tidepool Patrol, a short-cab beach truck carrying an ocean rescue board."""
from math import cos, exp, pi, sin, sqrt, tau

from coachwork import deck_surface, ellipse, end_inset, end_surface, side_surface, stripe
from geometry import Profile, divisions, lerp, oriented_normal, parametric, samples, sub


IVORY = "#f4efdf"
RAIL = "#495750"
BED = "#56635c"
WEBBING = "#35454b"
BED_FRONT, BED_BACK, BED_EDGE = .711, 2.500, .790
FLOOR = .859

SPEC = dict(
    external_fenders=True,
    id="tidepool", name="Tidepool Patrol", category="service",
    length=5.34, width=2.045, height=2.304, radius=.418, tire=.265,
    axles=(-1.569, 1.588), track=1.727, clearance=.358, arch_radius=.487,
    paint="#f4be27", accent="#df432b", trim="#716858", arch_material="rubber", roof_material=IVORY,
    rim=(8, .543, "steel"), rim_color="#c7c8b7",
    seats=(-.232,), doors=(-1.058, .297), pillars=(.297,), pillar_halfwidth=.032,
    windshield_end=-.593, rear_glass_start=.464, side_glass_end=.465,
    front_plate_y=.710, rear_plate_y=.710, plate_text="SURF36",
    bonnet=(
        ((-2.526, .419, 1, 0), (-2.311, .444, 1, .026), (-1.962, .489, 1, .040),
         (-1.623, .545, 1, .047), (-1.372, .602, 1, .037), (-1.198, .652, 1, 0)),
        ((-.121, 0), (-.055, .66), (.010, 1), (.030, .94), (.083, 0)),
    ),
    body=[
        (-2.617,.914,1.103,1.128), (-2.470,.966,1.137,1.150),
        (-2.161,.988,1.177,1.160), (-1.569,1.008,1.224,1.218),
        (-1.159,.982,1.240,1.266), (-.720,.974,1.253,1.270),
        (.300,.978,1.262,1.275), (.588,.970,1.270,1.283),
        (.638,.958,1.263,1.274), (.688,.995,1.292,1.314),
        (1.105,1.005,1.295,1.316), (1.588,1.012,1.309,1.331),
        (2.183,1.002,1.303,1.323), (2.496,.990,1.288,1.307),
        (2.618,.957,1.273,1.295),
    ],
    cabin=[
        (-1.170,1.246,1.259,.899,.893), (-.973,1.246,1.529,.924,.877),
        (-.743,1.255,1.839,.925,.841), (-.593,1.254,1.975,.925,.816),
        (-.410,1.256,2.018,.923,.811), (.050,1.259,2.026,.924,.820),
        (.330,1.266,2.019,.927,.824), (.464,1.272,1.997,.923,.831),
        (.524,1.275,1.826,.921,.844), (.585,1.273,1.476,.919,.878),
        (.617,1.273,1.282,.915,.911),
    ],
    deck_open=[(BED_FRONT,BED_BACK,BED_EDGE)],
)


def flank(z, t):
    axle = min(abs(z - a) for a in SPEC["axles"])
    shoulder = .027 * exp(-((t - .77) / .16) ** 2 - (axle / .60) ** 4)
    door_draw = .033 * exp(-((t - .44) / .19) ** 2 - ((z + .34) / .87) ** 4)
    return shoulder - door_draw


def _fascias(g):
    front = end_surface(g, -1)
    grille = [(-.502,.092),(-.447,.127),(.447,.127),(.502,.092),
              (.486,-.043),(.358,-.121),(-.358,-.121),(-.486,-.043)]
    end_inset(g,-1,1,0,.933,grille,[(.98,.95,.035,"paint"),(.94,.84,.042,RAIL),
              (.90,.74,.018,"dark")],"dark",max_step=.16)
    for y, width in ((.883,.354),(.930,.423),(.978,.432)):
        stripe(g,RAIL,[(-width,y+.013),(-.298,y),(.298,y),(width,y+.013)],
               .019,front,.035,(0,0,-1))
    for end in (-1,1):
        face = end_surface(g,end)
        edge = [(-.878,.052),(-.792,.103),(-.525,.101),(-.415,.075),
                (.415,.075),(.525,.101),(.792,.103),(.878,.052),
                (.830,-.073),(.653,-.104),(-.653,-.104),(-.830,-.073)]
        end_inset(g,end,1,0,.494,edge,[(.993,.96,.039,RAIL),
                  (.969,.82,.061,"dark"),(.924,.66,.066,RAIL)],RAIL,max_step=.19)
        for side in (-1,1):
            corner = end_surface(g,end,side)
            stripe(g,"rubber",[(.475,.543),(.585,.558),(.759,.556),(.820,.538)],
                   .030,corner,.069,(0,0,end))
        if end == -1:
            stripe(g,"metal",[(-.454,.434),(-.393,.414),(.393,.414),(.454,.434)],
                   .025,face,.068,(0,0,end))

    for side in (-1,1):
        front = end_surface(g,-1,side)
        shell = [(-.191,.069),(-.144,.093),(.140,.085),(.178,.058),
                 (.173,-.067),(.117,-.092),(-.124,-.082),(-.186,-.041)]
        end_inset(g,-1,side,.695,.973,shell,[(.96,.97,.033,"rubber"),
                  (.90,.85,.047,"metal"),(.86,.77,.024,"dark")],"dark")
        end_inset(g,-1,side,.650,.967,ellipse(.059,.046,14),[(.95,.95,.046,"metal"),
                  (.73,.75,.049,"dark"),(.60,.62,.057,"lamp")],"lamp",base_gap=.026)
        stripe(g,"lamp",[(.546,.982),(.566,1.015),(.751,1.018),(.785,1.002)],
               .022,front,.050,(0,0,-1))
        stripe(g,"amber",[(.806,1.009),(.830,.998),(.830,.939),(.792,.931)],
               .021,front,.047,(0,0,-1))

        aft = end_surface(g,1,side)
        tower = [(-.086,.164),(-.062,.193),(.073,.193),(.093,.141),
                 (.082,-.149),(.042,-.187),(-.076,-.163)]
        end_inset(g,1,side,.823,1.036,tower,[(.99,.98,.020,"rubber"),
                  (.90,.94,.037,RAIL),(.83,.88,.029,"#622d2b")],"#73282b")
        for y in (1.072,1.127):
            stripe(g,"brake",[(.768,y-.014),(.780,y+.012),(.855,y+.012),(.869,y)],
                   .027,aft,.045,(0,0,1))
        stripe(g,"reverse_lens",[(.779,.987),(.851,.987)],.038,aft,.044,(0,0,1))
        stripe(g,"amber",[(.781,.929),(.847,.929)],.028,aft,.044,(0,0,1))

    rear = end_surface(g,1)
    gate = [(-.704,1.254),(-.710,.881),(-.641,.817),(.641,.817),(.710,.881),(.704,1.254)]
    stripe(g,"dark",gate,.011,rear,.008,(0,0,1))
    for side in (-1,1):
        face = end_surface(g,1,side)
        stripe(g,IVORY,[(.124,.935),(.474,.935),(.674,1.055)],.092,face,.008,(0,0,1))
        stripe(g,"accent",[(.124,.932),(.474,.932),(.674,1.052)],.056,face,.012,(0,0,1))
        pa,pb = face(.465,.832,.015),face(.608,.832,.015)
        g.cylinder("metal",pa,pb,.019,10)
    g.box("dark",rear(0,1.183,.016),(.236,.063,.029),.010)
    g.box("metal",rear(0,1.195,.033),(.151,.016,.018),.005)


def _wheel_arch(g, axle, side):
    radius = g.spec["radius"]
    # Match the rolled wheel opening. Only the last 24 mm of each leg turn
    # back into the rocker, where two support rows describe the rounded toe.
    toe = .024
    leg = [(g.sill + rise - radius) / g.arch for rise in (0, .006, toe)]
    path = leg + samples(0, pi, pi / 32) + [pi - t for t in reversed(leg)]
    section = (0, .25 * pi, .46 * pi, .65 * pi, .83 * pi, pi)
    facing = (side, 0, 0)

    def skin(t, u):
        angle = min(pi, max(0, t))
        stem_y = radius - g.arch * abs(t - angle)
        height = min(1, max(0, (stem_y - g.sill) / toe))
        roll = sqrt(height * (2 - height))
        width = .0355 - .032 * lerp(.84, 1, roll) * cos(u)
        lip = lerp(.001, .0025, (1 - cos(u)) * .5)
        depth = lerp(-.002, lip + .0255 * sin(u), roll)
        radial = g.arch + width
        return g.side_point(axle - radial * cos(angle), stem_y + radial * sin(angle), side, depth)

    # Both material joints use the same tangent across the elliptical section.
    grid = []
    for t in path:
        row = []
        for u in section:
            along = sub(skin(min(path[-1], t + .0007), u), skin(max(path[0], t - .0007), u))
            across = sub(skin(t, min(pi, u + .0007)), skin(t, max(0, u - .0007)))
            row.append((skin(t, u), oriented_normal(along, across, facing)))
        grid.append(row)
    for material, a, b in (("dark", 0, 1), (RAIL, 1, 3), ("rubber", 3, 5)):
        g.sheet(material, [row[a:b + 1] for row in grid], facing)


def _bodywork(g):
    # A stepped shear stripe stays above the tires and breaks at each door seal.
    wave = Profile([(-2.486,1.050,.036),(-1.591,1.068,.060),(-1.079,1.036,.068),
                    (-.626,.909,.071),(-.319,.870,.073),(.080,.899,.079),
                    (.531,1.039,.071),(.829,1.082,.064),(1.588,1.093,.052),
                    (2.176,1.103,.044),(2.476,1.164,.030)])
    for side in (-1,1):
        flank_surface = side_surface(g,side)
        for start,end in ((-2.486,-1.067),(-1.048,.287),(.306,.621),(.655,2.476)):
            zs = divisions([start,end,*[z for z in wave.z if start < z < end]],.090)
            last = None
            for z in zs:
                mid, half = wave(z)
                edge = [flank_surface(z,mid + h,.010) for h in
                        (-half-.014,-half,half,half+.028)]
                if last:
                    for j,mat in enumerate((IVORY,"accent",IVORY)):
                        g.quad(mat,last[j],edge[j],edge[j+1],last[j+1],(side,0,0))
                last = edge
        # A quartered flotation ring sits above the wave on the cab door.
        for i in range(8):
            angles = samples(i*pi/4,(i+1)*pi/4,pi/18)
            path = [(-.329+.087*cos(a),1.098+.087*sin(a)) for a in angles]
            stripe(g,IVORY if i%2 else "accent",path,.031,flank_surface,.012,(side,0,0))
        for axle in SPEC["axles"]:
            _wheel_arch(g, axle, side)

        for z in (-.742,.267):
            g.beam("metal",(side*.841,.412,z),(side*.990,.342,z),.026)
        g.box(RAIL,(side*.991,.349,-.250),(.130,.065,1.498),.021)
        g.box("rubber",(side*1.005,.383,-.250),(.081,.012,1.314),.004)

        stripe(g,"dark",[(-2.401,.699),(-1.922,.754),(-1.404,.811),(-1.220,.838)],
               .010,deck_surface(g,side),.006,(0,1,0))


def _bed(g):
    def pt(x,y,z):
        return x,y,g.deck_point(z,x)[2]

    for z,normal in ((BED_FRONT,1),(BED_BACK,-1)):
        xs = samples(-BED_EDGE,BED_EDGE,.20)
        for a,b in zip(xs,xs[1:]):
            g.quad(BED,pt(a,FLOOR,z),pt(b,FLOOR,z),
                   g.deck_point(z,b),g.deck_point(z,a),(0,0,normal))

    floor = [(-.474,0)]
    for x in (-.344,-.172,0,.172,.344):
        floor += [(x+offset,y) for offset,y in ((-.048,0),(-.032,.016),(.032,.016),(.048,0))]
    floor.append((.474,0))
    for a,b in zip(floor,floor[1:]):
        g.quad(BED,pt(a[0],FLOOR+a[1],BED_FRONT),pt(b[0],FLOOR+b[1],BED_FRONT),
               pt(b[0],FLOOR+b[1],BED_BACK),pt(a[0],FLOOR+a[1],BED_BACK),(0,1,0))
    # Each wheel housing sits under a pair of white equipment lockers. Their
    # chamfered inner walls leave a continuous central loading channel.
    section = ((.464,FLOOR-.012),(.464,1.319),(.475,1.391),(.511,1.440),
               (.752,1.440),(.808,1.393),(.808,1.269),(.769,1.037),(.647,1.014),(.604,FLOOR-.012))
    materials = (BED,RAIL,IVORY,IVORY,IVORY,IVORY,BED,BED,BED,BED)
    for side in (-1,1):
        for za,zb in ((BED_FRONT,1.538),(1.552,BED_BACK)):
            last = None
            for z,drop in ((za,.014),(za+.025,0),(zb-.025,0),(zb,.014)):
                ring = [pt(side*x,y-(drop if y>1.3 else 0),z) for x,y in section]
                if last:
                    for j,mat in enumerate(materials):
                        k=(j+1)%len(ring)
                        dx=section[k][0]-section[j][0]
                        dy=section[k][1]-section[j][1]
                        g.quad(mat,last[j],last[k],ring[k],ring[j],(-side*dy,dx,0))
                if z in (za,zb):
                    center=pt(side*.628,1.186,z)
                    for a,b in zip(ring,ring[1:]+ring[:1]):
                        g.tri(BED,center,a,b,(0,0,-1 if z==za else 1))
                last=ring
            latch=(za+zb)*.5
            g.box("dark",pt(side*.582,1.445,latch),(.099,.018,.050),.007)
            g.box("metal",pt(side*.582,1.455,latch-.004),(.065,.012,.018),.003)


def _beacons(g):
    for side in (-1,1):
        x,y,z = g.cabin_top(-.399,side*.747)
        g.cylinder("dark",(x,y-.012,z),(x,y+.032,z),.081,12)
        rows = ((.022,.076,.068),(.038,.104,.085),(.060,.101,.082),
                (.132,.091,.073),(.157,.071,.055),(.165,.050,.037))
        mats = (RAIL,"metal","amber" if side<0 else "brake",
                "amber" if side<0 else "brake",IVORY)
        last = None
        for i,(h,rx,rz) in enumerate(rows):
            ring = [(x+rx*cos(a*tau/12),y+h,z+rz*sin(a*tau/12)) for a in range(12)]
            for j,p in enumerate(ring):
                k=(j+1)%len(ring)
                if last:
                    g.quad(mats[i-1],last[j],last[k],ring[k],p,(p[0]-x,.009,p[2]-z))
                if i==len(rows)-1:
                    g.tri(IVORY,(x,y+h,z),p,ring[k],(0,1,0))
            last=ring


# Half breadth, keel and deck height. The blunt tail and rising, narrow nose
# define the board independently of the shape of the carrier below it.
BOARD = Profile([
    (-.982,.020,2.273,2.304),(-.938,.091,2.245,2.288),(-.810,.180,2.205,2.271),
    (-.565,.271,2.170,2.252),(-.229,.321,2.144,2.243),(.259,.349,2.131,2.237),
    (.763,.352,2.130,2.236),(1.386,.337,2.129,2.235),(1.941,.303,2.133,2.234),
    (2.266,.266,2.144,2.233),(2.488,.217,2.155,2.231),(2.561,.163,2.162,2.226),
    (2.584,.108,2.165,2.219),
])


def _board_face(z, fraction, upper=True):
    w,lo,hi = BOARD(z)
    crown = sqrt(max(0,1-fraction*fraction))
    return w*fraction,lerp(lo,hi,.5+(.5 if upper else -.5)*crown),z


def _rescue_board(g):
    def skin(z, angle):
        w,lo,hi = BOARD(z)
        return w*sin(angle),lerp(lo,hi,.5+.5*cos(angle)),z

    angles = samples(0,tau,tau/20)
    for za,zb,colour in ((BOARD.z[0],-.758,IVORY),(-.758,-.690,"accent"),
                         (-.690,-.616,IVORY),(-.616,BOARD.z[-1],"accent")):
        zs = divisions([za,zb,*[z for z in BOARD.z if za<z<zb]],.19)
        for a,b in zip(angles,angles[1:]):
            mid = (a+b)*.5
            mat = IVORY if abs(cos(mid)) < .20 else colour
            parametric(g,mat,zs,[a,b],skin,(sin(mid),cos(mid),0))
    for z,end,mat in ((BOARD.z[0],-1,IVORY),(BOARD.z[-1],1,"accent")):
        w,lo,hi = BOARD(z)
        for a,b in zip(angles,angles[1:]):
            g.tri(mat,(0,(lo+hi)*.5,z),skin(z,a),skin(z,b),(0,0,end))

    # Two grippy EVA standing pads are cut to the crown of the working deck.
    for side in (-1,1):
        last = None
        for z,outer in ((.043,.31),(.133,.58),(.267,.68),(.633,.69),(1.138,.68),
                        (1.493,.66),(1.729,.60),(1.866,.43),(1.900,.28)):
            row = []
            for u in (.08,outer*.65,outer):
                x,y,_ = _board_face(z,side*u)
                row.append((x,y+.003,z))
            if last:
                for j in (0,1):
                    g.quad("#5a6964",last[j],row[j],row[j+1],last[j+1],(0,1,0))
            last=row
        for center in (-.127,1.255,1.766):
            last = None
            for dz,lift in ((-.117,0),(-.089,.040),(-.061,.050),(.061,.050),
                            (.089,.040),(.117,0)):
                x,y,z = _board_face(center+dz,side*.80)
                p = (x,y+lift+.005,z)
                if last:
                    g.cylinder("rubber",last,p,.012,8)
                if abs(dz)==.117:
                    g.box(WEBBING,(x,y+.003,z),(.054,.014,.050),.004)
                last=p
    # The skeg projects into the clear space behind the aft crossmember.
    last = None
    for y,front,back,half in ((2.168,2.212,2.468,.021),(2.109,2.251,2.439,.017),
                              (1.992,2.357,2.453,.011),(1.943,2.431,2.470,.004)):
        ring = [(0,y,front),(half,y,lerp(front,back,.31)),(0,y,back),
                (-half,y,lerp(front,back,.31))]
        if last:
            for j in range(4):
                k=(j+1)%4
                g.quad(RAIL,last[j],ring[j],ring[k],last[k],(1 if j<2 else -1,0,0))
        last=ring
    g.quad(RAIL,*last,(0,-1,0))


def _carrier(g):
    bars = ((.918,.751,1.219),(2.316,2.121,1.996))
    for base,cross,brace in bars:
        for side in (-1,1):
            crown = (side*.734,2.062,cross)
            for z,rad in ((base,.041),(brace,.025)):
                x,y,mz = g.deck_point(z,side*.862)
                g.box(RAIL,(x,y+.012,mz),(.132,.029,.141),.005)
                for dz in (-.048,.048):
                    g.cylinder("metal",(x+side*.041,y+.024,mz+dz),
                               (x+side*.041,y+.033,mz+dz),.010,6)
                g.beam(RAIL,(x,y+.023,mz),crown,rad)
        g.box("metal",(0,2.064,cross),(1.604,.075,.088),.013)

        # A foam saddle follows the board's underside along both edges of the bar.
        old = None
        for u in samples(-.8,.8,.2):
            edge = []
            for z in (cross-.049,cross+.049):
                x,y,_ = _board_face(z,u,False)
                edge.extend(((x,2.099,z),(x,y+.002,z)))
            if old:
                for a,b,normal in ((0,1,(0,0,-1)),(1,3,(0,1,0)),(3,2,(0,0,1))):
                    g.quad("rubber",old[a],edge[a],edge[b],old[b],normal)
            if abs(u)>.799:
                g.quad("rubber",edge[0],edge[1],edge[3],edge[2],(u,0,0))
            old=edge

        # A continuous webbing loop wraps over the board, under the bar and
        # through a metal cam on its starboard drop.
        def strap(z):
            width=BOARD(z)[0]
            row=[(-width-.097,2.022,z),(-width-.097,2.076,z)]
            for u in (-1,-.93,-.79,-.56,-.27,0,.27,.56,.79,.93,1):
                x,y,_ = _board_face(z,u)
                row.append((x,y+.006,z))
            row+= [(width+.097,2.076,z),(width+.097,2.022,z),row[0]]
            return row
        fore,aft = strap(cross-.023),strap(cross+.023)
        for j in range(len(fore)-1):
            a,b = fore[j],fore[j+1]
            g.quad(WEBBING,a,b,aft[j+1],aft[j],(a[1]-b[1],b[0]-a[0],0))
        buckle_x,rail_y,_ = _board_face(cross,1)
        buckle_x+=.0485
        buckle_y=(rail_y+.006+2.076)*.5
        g.beam("metal",(buckle_x,buckle_y,cross-.031),(buckle_x,buckle_y,cross+.031),.010)
    for side in (-1,1):
        g.beam(RAIL,(side*.737,2.045,bars[0][1]),(side*.737,2.045,bars[1][1]),.023)


def detail(g):
    _fascias(g)
    _bodywork(g)
    _bed(g)
    _beacons(g)
    _carrier(g)
    _rescue_board(g)
