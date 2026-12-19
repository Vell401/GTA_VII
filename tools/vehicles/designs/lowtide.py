"""Lowtide Mini, an iris-lacquer single-cab stepside with a shaved roll pan."""
from bisect import bisect_right
from math import exp

from coachwork import deck_surface, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, body_stations, divisions, lerp, parametric, samples, smooth


BED_FRONT, BED_BACK = .415, 2.116
BED_OPEN, BED_ROOT = .642, .689
REAR_AXLE = 1.309
FLOOR = .465

SPEC = dict(
    id="lowtide", name="Lowtide Mini", category="pickup",
    length=4.51, width=1.774, height=1.429, radius=.292, tire=.232,
    axles=(-1.361, REAR_AXLE), track=1.452, clearance=.147, arch_radius=.326,
    paint="#7653a6", accent="#62d9c7", trim="#777281", rim_color="#c3c6c9",
    rim=(5, .739, "blade"), seats=(-.179,), doors=(-.978, .135), pillars=(),
    windshield_end=-.602, rear_glass_start=.154, side_glass_end=.018,
    front_plate_y=.451, rear_plate_y=.345, plate_text="LOW934",
    body=[
        (-2.205,.803,.743,.757),(-2.137,.823,.761,.779),(-2.010,.842,.783,.804),
        (-1.813,.858,.808,.832),(-1.600,.870,.829,.852),(-1.364,.871,.846,.867),
        (-1.140,.855,.858,.875),(-.918,.842,.863,.880),(-.565,.836,.866,.883),
        (.134,.838,.871,.887),(.254,.838,.870,.885),(.298,.815,.864,.878),
        (.321,.789,.854,.868),(.350,.760,.863,.879),(BED_FRONT,.744,.874,.887),
        (.526,.745,.854,.872),(.633,.752,.824,.849),(.749,.776,.790,.823),
        (.866,.811,.765,.805),(.981,.841,.753,.797),(1.102,.857,.751,.795),
        (REAR_AXLE,.864,.756,.799),(1.512,.857,.751,.795),(1.633,.842,.753,.797),
        (1.749,.816,.765,.805),(1.867,.780,.791,.824),(1.977,.754,.826,.849),
        (2.057,.745,.853,.870),(BED_BACK,.744,.869,.883),(2.233,.746,.860,.872),
    ],
    bonnet=(
        [(-2.151,.509,.73,0),(-2.040,.525,.87,.004),(-1.815,.550,1,.008),
         (-1.565,.578,1.04,.010),(-1.341,.603,1,.009),(-1.214,.619,.90,.005),
         (-1.138,.629,.77,0)],
        [(-.130,0),(-.082,.26),(-.029,.77),(.008,1),(.032,.92),(.068,.34),(.102,0)],
    ),
    cabin=[
        (-1.123,.861,.873,.776,.770),(-.996,.862,1.020,.782,.758),
        (-.804,.863,1.249,.781,.721),(-.602,.864,1.382,.779,.690),
        (-.496,.866,1.418,.779,.682),(-.280,.867,1.429,.780,.680),
        (.054,.868,1.423,.780,.681),(.154,.868,1.407,.779,.684),
        (.185,.868,1.360,.778,.692),(.236,.868,1.111,.775,.731),
        (.273,.867,.877,.772,.765),
    ],
    deck_open=[(BED_FRONT, BED_BACK, BED_ROOT)],
)


def flank(z, t):
    door = smooth(-1.34, -.900, z) * (1 - smooth(.14, .320, z))
    swage = .014 * exp(-((t - .75) / .14) ** 2) - .019 * exp(-((t - .47) / .21) ** 2)
    wing = 1 - smooth(.32, .68, abs(z - REAR_AXLE))
    lower_return = .027 * exp(-((t - .28) / .23) ** 2)
    return door * swage + wing * lower_return


# The wheel openings live in the broad lower wings. A narrow, straight cargo
# box rises from their crowns and rolls over into the inside of the bed.
RAIL_SECTION = Profile([
    (0, BED_ROOT, 0), (.10, .684, .004), (.21, .680, .043), (.31, .679, .12),
    (.66, .678, .84), (.76, .677, .947), (.84, .673, .989), (.91, .666, 1),
    (1, BED_OPEN, 1),
])


def _rail_point(g, z, x, rise=1):
    p = g.deck_point(z, x)
    along = (z - BED_FRONT) / (BED_BACK - BED_FRONT)
    crown = lerp(g.deck_point(BED_FRONT, x)[1], g.deck_point(BED_BACK, x)[1], along)
    return x, lerp(p[1], crown, rise), p[2]


def _bed(g, stations):
    # The inside tub and the corrugations share one continuous pressed floor.
    def floor(x, z):
        tub = smooth(.454, .580, abs(x)) * (1 - smooth(.195, .487, abs(z - REAR_AXLE)))
        rib = max(0, 1 - smooth(.011, .030, abs(x - .133 * round(x / .133))))
        rib *= (1 - smooth(.404, .440, abs(x))) * smooth(BED_FRONT, BED_FRONT + .13, z)
        rib *= 1 - smooth(BED_BACK - .12, BED_BACK, z)
        return x, FLOOR + .208 * tub + .013 * rib, g.deck_point(z, x)[2]

    xs = [-.454, .454]
    for lane in range(-3, 4):
        xs.extend(lane * .133 + d for d in (-.031, -.019, -.010, .010, .019, .031))
    roll_z = [BED_FRONT,BED_FRONT+.065,BED_FRONT+.13,BED_BACK-.12,BED_BACK-.06,BED_BACK]
    parametric(g, "#504762", sorted(xs), roll_z, floor, (0, 1, 0))
    rim_z = [z for z in stations if BED_FRONT <= z <= BED_BACK]
    tub_z = [REAR_AXLE+d for d in (-.487,-.430,-.34,-.25,-.195,0,.195,.25,.34,.430,.487)]
    zs = sorted(set(rim_z + tub_z + roll_z))

    for side in (-1, 1):
        tub_x = [side*x for x in (.454,.482,.515,.549,.580,.612)]
        parametric(g, "#504762", tub_x, zs, floor, (0, 1, 0))

        def rail(z, t):
            x, rise = RAIL_SECTION(t)
            return _rail_point(g, z, side * x, rise)
        parametric(g, "paint", rim_z, RAIL_SECTION.z, rail, (side, .7, 0))

        def wall(z, t):
            top = _rail_point(g, z, side * BED_OPEN)
            toe = floor(side * .612, z)
            x = .612 - .007 * smooth(0, .13, t) + .037 * smooth(.53, 1, t)
            return side * x, lerp(toe[1], top[1], t), lerp(toe[2], top[2], t)
        parametric(g, "paint", zs, [0,.12,.32,.54,.70,.84,1], wall, (-side, 0, 0))
        def cap(z, x, gap):
            px, y, pz = _rail_point(g, z, side * x)
            return px, y + gap, pz
        for z in (.562, 1.941):
            aperture = [(z-.039,.649),(z+.027,.649),(z+.039,.653),
                        (z+.032,.663),(z-.030,.663),(z-.040,.659)]
            patch(g, "rubber", aperture, cap, .0015, (0,1,0))

    for z, facing in ((BED_FRONT, 1), (BED_BACK, -1)):
        def cross_wall(u, t):
            half_width = .612 - .007 * smooth(0, .13, t) + .037 * smooth(.53, 1, t)
            x = u * half_width
            lid = g.deck_point(z, x)
            shoulder = .013 * exp(-((t - .76) / .085) ** 2) * (1 - smooth(.84, 1, abs(u)))
            return x, lerp(FLOOR, lid[1], t), lid[2] + facing * shoulder
        parametric(g, "paint", [-1,-.84,-.53,0,.53,.84,1],
                   [0,.28,.54,.68,.76,.84,1], cross_wall, (0,0,facing))


COACHLINE = Profile([
    (-.944,.315,.002),(-.831,.321,.012),(-.416,.335,.014),(.121,.354,.014),
    (.342,.378,.014),(.550,.418,.014),(.748,.491,.014),(.953,.592,.014),
    (1.138,.674,.013),(1.294,.714,.013),(1.443,.693,.013),(1.624,.624,.014),
    (1.832,.525,.014),(1.995,.464,.010),(2.127,.427,.0015),
])


def _coachline(g, side, stations):
    def ribbon(z, offset):
        height, half_width = COACHLINE(z)
        y = height + offset * half_width
        # Between two stamped sections the triangles span a chord. Follow it
        # through the tucked-in front of the bed as well as over the wing.
        index = bisect_right(stations, z)
        left, right = stations[index-1], stations[index]
        a = g.side_point(left, y, side)
        b = g.side_point(right, y, side)
        t = (z - left) / (right - left)
        return lerp(a[0],b[0],t) + side*.003, y, lerp(a[2],b[2],t)

    # Each painted panel ends at its shut line. On the wing the same two
    # ribbons sweep above the rolled edge and taper into the rear marker.
    for start, end in ((COACHLINE.z[0],.131),(.139,.318),(.324,COACHLINE.z[-1])):
        zs = divisions([start,end,*(z for z in stations + COACHLINE.z if start < z < end)],.052)
        for material, edges in (("accent",[-1,1]),("#f49b72",[-2.25,-1.59])):
            parametric(g, material, zs, edges, ribbon, (side,0,0))


def _side(g, side):
    face, outward = side_surface(g, side), (side, 0, 0)
    # A molded step returns to the cab rocker and disappears into the outboard
    # fender. The rubber grip sits on its actual horizontal tread.
    stations = [(.340,.001),(.381,.057),(.446,.103),(.564,.118),
                (.668,.109),(.773,.081),(.848,.037),(.900,.001)]
    previous = None
    for z, reach in stations:
        inside, y, pz = face(z, .244, -.005)
        row = [(inside + side * reach * u, y + dy, pz) for u,dy in
               ((0,.009),(.14,.014),(.84,.013),(1,.003),(.97,-.033),(.64,-.058),(0,-.058))]
        if previous:
            for i, normal in enumerate(((0,1,0),(0,1,0),(side,.72,0),(side,0,0),
                                        (side,-.60,0),(0,-1,0))):
                g.quad("paint", previous[i],row[i],row[i+1],previous[i+1],normal)
        previous = row
    for z in (.490,.530,.570,.610,.650):
        x,y,pz = face(z,.244,-.005)
        g.box("rubber",(x+side*.056,y+.014,pz),(.062,.006,.014),.002)

    stripe(g,"dark",[(.321,.243),(.321,.491),(.321,.701),(.321,.847)],
           .010,face,.005,outward,max_step=.072)
    if side < 0:
        door = [(.475,.677),(.489,.658),(.584,.657),(.602,.674),
                (.601,.736),(.587,.751),(.490,.751),(.475,.737)]
        stripe(g,"dark",door,.006,face,.006,outward,closed=True)


def _air_dam(g):
    # A single curved extrusion turns both corners of the painted chin and
    # thins out before the front wheel opening.
    side_span = .403
    corners = samples(0,side_span,.082)
    outline = [("side",-1,d) for d in reversed(corners[1:])]
    outline += [("front",u,0) for u in samples(-1,1,.125)]
    outline += [("side",1,d) for d in corners[1:]]
    previous = None
    for part, u, distance in outline:
        row = []
        fade = 1 - smooth(.130,side_span,distance)
        for height, depth in ((.239,.002),(.213,.030),(.151,.064),
                              (.112,.054),(.110,.025),(.145,-.005)):
            y = lerp(.177, height + .014*abs(u)**2, fade)
            if part == "front":
                x = u * g.side_point(g.front,y)[0]
                p = g.end_point(-1,x,y,depth*(1-.45*abs(u)**3))
                row.append((p[0]+u**3*.45*depth,y,p[2]))
            else:
                turn = smooth(0,.15,distance)
                p = g.side_point(g.front+distance,y,u,fade*depth*lerp(.45,1,turn))
                row.append((p[0],y,p[2]-.55*depth*fade*(1-turn)))
        if previous:
            for i,ny in enumerate((.75,.28,-.35,-1,-1)):
                normal = (u if part == "side" else u*.55, ny,
                          -1 if part == "front" else -(1-smooth(0,.15,distance)))
                g.quad("paint",previous[i],row[i],row[i+1],previous[i+1],normal)
        previous = row


def _nose(g):
    face = end_surface(g,-1)
    outward = (0,0,-1)
    grille = [(-.347,.045),(-.312,.064),(.312,.064),(.347,.045),
              (.326,-.031),(.292,-.047),(-.292,-.047),(-.326,-.031)]
    end_inset(g,-1,1,0,.644,grille,[(.98,.90,.023,"paint"),(.94,.77,.011,"dark")],"dark")
    for y,half in ((.630,.306),(.661,.320)):
        stripe(g,"#69737d",[(-half,y+.003),(0,y),(half,y+.003)],.011,face,.024,outward)
    intake = [(-.540,.050),(-.502,.064),(.502,.064),(.540,.050),(.466,-.039),
              (.428,-.049),(-.428,-.049),(-.466,-.039)]
    end_inset(g,-1,1,0,.292,intake,[(.98,.92,.035,"paint"),(.937,.68,.010,"dark")],"dark")
    stripe(g,"#414247",[(-.459,.297),(0,.292),(.459,.297)],.011,face,.019,outward)
    for side in (-1,1):
        half = end_surface(g,-1,side)
        lamp = [(-.180,.049),(-.151,.066),(.132,.066),(.181,.044),(.184,-.019),
                (.152,-.057),(-.144,-.056),(-.180,-.036)]
        end_inset(g,-1,side,.570,.654,lamp,
                  [(.985,.94,.021,"paint"),(.957,.86,.022,"rubber"),(.916,.77,.014,"chrome")],
                  "#657681")
        for x,w in ((.492,.070),(.622,.051)):
            bowl = [(-w,.032),(w-.014,.036),(w,.022),(w,-.019),
                    (w-.016,-.036),(-w+.012,-.033),(-w,-.019)]
            end_inset(g,-1,side,x,.655,bowl,
                      [(.94,.90,.025,"chrome"),(.76,.67,.019,"#bdc9c7")],
                      "lamp",base_gap=.015)
        patch(g,"amber",[(.690,.692),(.716,.689),(.730,.679),(.731,.646),
                         (.713,.625),(.690,.622)],half,.023,outward)
        # Molded diffuser flutes subdivide the broad period composite lens.
        for x in (.450,.476,.507,.535,.607,.631,.652):
            stripe(g,"#c0d0d1",[(x-.004,.638),(x,.673)],.004,half,.027,outward)
        crease = [(-2.187,0),(-2.185,.378),(-2.171,.516),(-2.139,.578),
                  (-2.056,.617),(-1.811,.652),(-1.538,.682),(-1.124,.727)]
        stripe(g,"dark",crease,.0045,deck_surface(g,side),.0025,(0,1,0),max_step=.049)
    _air_dam(g)


def _tail(g):
    face, outward = end_surface(g,1), (0,0,1)
    gate = [(-.631,.126),(-.610,.148),(.610,.148),(.631,.126),(.623,-.119),
            (.592,-.147),(-.592,-.147),(-.623,-.119)]
    end_inset(g,1,1,0,.698,gate,[(.985,.962,.012,"rubber"),(.964,.903,.021,"paint"),
              (.925,.765,.015,"paint")],"paint",max_step=.15)
    pull = [(-.081,.018),(-.066,.028),(.066,.028),(.081,.018),
            (.070,-.020),(-.068,-.020)]
    end_inset(g,1,1,0,.790,pull,[(.95,.85,.025,"paint"),(.83,.63,.022,"dark")],
              "dark",base_gap=.016)
    stripe(g,"#91869a",[(-.052,.793),(0,.796),(.052,.793)],.010,face,.030,outward)
    # Long oval lamps sit beneath the gate in the smooth, body-colour roll pan.
    for side in (-1,1):
        half = end_surface(g,1,side)
        lens = [(-.157,.013),(-.143,.031),(-.111,.037),(.122,.036),(.151,.028),
                (.163,.009),(.158,-.013),(.138,-.028),(-.116,-.032),(-.148,-.025)]
        end_inset(g,1,side,.514,.473,lens,
                  [(.981,.90,.012,"rubber"),(.947,.82,.014,"#712b3b")],"brake")
        patch(g,"reverse_lens",[(.377,.470),(.389,.451),(.422,.450),(.423,.493),
                        (.393,.495),(.381,.488)],half,.017,outward)
        for y in (.469,.486):
            stripe(g,"#a63a51",[(.445,y),(.583,y+.002),(.651,y+.001)],.004,half,.017,outward)
        stripe(g,"brake",[(2.189,.476),(2.144,.478),(2.070,.479)],.015,
               side_surface(g,side),.006,(side,0,0))
        # Sliding rear-window seals follow the steep backlight in three dimensions.
        rail = [g.cabin_top(lerp(g.backlight,g.tailglass,t),side*.303) for t in (.20,.38,.64,.82)]
        rail = [(x,y+.003,z+.007) for x,y,z in rail]
        for a,b in zip(rail,rail[1:]):
            g.beam("rubber",a,b,.008)


def detail(g):
    stations = body_stations(g)
    _bed(g, stations)
    for side in (-1,1):
        _side(g,side)
        _coachline(g,side,stations)
    _nose(g)
    _tail(g)
