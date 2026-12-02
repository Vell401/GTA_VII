"""Lowtide Mini, an iris-lacquer single-cab stepside with a shaved roll pan."""
from math import exp

from coachwork import deck_surface, end_inset, end_surface, patch, side_surface, stripe
from geometry import divisions, lerp, parametric, samples, smooth


BED_FRONT, BED_BACK, BED_OPEN = .415, 2.116, .642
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
        (-2.205,.803,.743,.757),(-2.123,.833,.774,.787),(-1.829,.859,.802,.821),
        (-1.361,.875,.840,.854),(-1.078,.848,.859,.873),(-.565,.836,.866,.883),
        (.134,.838,.871,.887),(.254,.838,.870,.885),(.298,.815,.864,.878),
        (.320,.790,.847,.855),(.346,.756,.870,.881),(.412,.728,.877,.887),
        (.668,.716,.875,.886),(.988,.721,.879,.891),(REAR_AXLE,.725,.886,.897),
        (1.609,.721,.883,.895),(1.932,.717,.876,.889),(2.117,.742,.872,.883),
        (2.233,.746,.860,.872),
    ],
    cabin=[
        (-1.123,.861,.873,.776,.770),(-.996,.862,1.020,.782,.758),
        (-.804,.863,1.249,.781,.721),(-.602,.864,1.382,.779,.690),
        (-.496,.866,1.418,.779,.682),(-.280,.867,1.429,.780,.680),
        (.054,.868,1.423,.780,.681),(.154,.868,1.407,.779,.684),
        (.185,.868,1.360,.778,.692),(.236,.868,1.111,.775,.731),
        (.273,.867,.877,.772,.765),
    ],
    deck_open=[(BED_FRONT, BED_BACK, BED_OPEN)],
)


def flank(z, t):
    # The upper bed rails remain parallel. The rear quarter bulges out below
    # them and falls back into the recessed steps on each side of the wheel.
    dz = abs(z - REAR_AXLE)
    span = 1 - smooth(.265, .656, dz)
    skirt = 1 - smooth(.63, .99, t)
    flare = .228 * span * skirt
    cab = (1 - smooth(.20, .33, z)) * smooth(-2.16, -1.87, z)
    swage = .022 * exp(-((t - .76) / .090) ** 2) - .031 * exp(-((t - .49) / .19) ** 2)
    return flare + cab * swage


def _bed(g):
    # The inside tub and the corrugations share one continuous pressed floor.
    def floor(x, z):
        tub = smooth(.454, .580, abs(x)) * (1 - smooth(.195, .487, abs(z - REAR_AXLE)))
        rib = max(0, 1 - smooth(.011, .030, abs(x - .133 * round(x / .133))))
        rib *= (1 - smooth(.404, .440, abs(x))) * smooth(BED_FRONT, BED_FRONT + .13, z)
        rib *= 1 - smooth(BED_BACK - .12, BED_BACK, z)
        return x, FLOOR + .208 * tub + .013 * rib, g.deck_point(z, x)[2]

    xs = [-.612, -.580, -.549, -.515, -.482, -.454, .454, .482, .515, .549, .580, .612]
    for lane in range(-3, 4):
        xs.extend(lane * .133 + d for d in (-.031, -.019, -.010, .010, .019, .031))
    zs = divisions([BED_FRONT,BED_FRONT+.065,BED_FRONT+.13,
                    *(REAR_AXLE+d for d in (-.487,-.430,-.34,-.25,-.195,0,.195,.25,.34,.430,.487)),
                    BED_BACK-.12,BED_BACK-.06,BED_BACK], .24)
    parametric(g, "#504762", sorted(xs), zs, floor, (0, 1, 0))

    for side in (-1, 1):
        def wall(z, t):
            top = g.deck_point(z, side * BED_OPEN)
            toe = floor(side * .612, z)
            x = .612 - .007 * smooth(0, .13, t) + .037 * smooth(.53, 1, t)
            return side * x, lerp(toe[1], top[1], t), lerp(toe[2], top[2], t)
        parametric(g, "paint", zs, [0,.12,.32,.54,.70,.84,1], wall, (-side, 0, 0))
        # Two recessed mounting pockets in each painted rail.
        for z in (.562, 1.941):
            aperture = [(z-.039,.653),(z+.027,.653),(z+.039,.658),
                        (z+.032,.674),(z-.030,.674),(z-.040,.669)]
            patch(g, "rubber", aperture, deck_surface(g, side), .003, (0,1,0))

    for z, facing in ((BED_FRONT, 1), (BED_BACK, -1)):
        def cross_wall(u, t):
            half_width = .612 - .007 * smooth(0, .13, t) + .037 * smooth(.53, 1, t)
            x = u * half_width
            lid = g.deck_point(z, x)
            shoulder = .013 * exp(-((t - .76) / .085) ** 2) * (1 - smooth(.84, 1, abs(u)))
            return x, lerp(FLOOR, lid[1], t), lid[2] + facing * shoulder
        parametric(g, "paint", [-1,-.84,-.53,0,.53,.84,1],
                   [0,.28,.54,.68,.76,.84,1], cross_wall, (0,0,facing))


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

    # The aqua band and melon pinline turn upward behind the door, with a
    # small break at the cab/bed joint and a separate flash behind the arch.
    for lower, upper in ((-.944,.306),(.348,.886)):
        def sweep(z):
            return .313 + .026 * (z+.94) + .111 * smooth(.025,.406,z)
        path = [(z, sweep(z)) for z in divisions([lower,upper] +
                [k for k in (.025,.110,.211,.300,.406,.538,.730) if lower < k < upper],.19)]
        stripe(g,"accent",path,.025,face,.006,outward,max_step=.059)
        stripe(g,"#f49b72",[(z,y-.027) for z,y in path],.010,face,.006,outward,max_step=.059)
    patch(g,"accent",[(1.699,.451),(1.839,.467),(2.137,.469),
                      (2.007,.443),(1.753,.440)],face,.007,outward,max_step=.070)
    stripe(g,"#f49b72",[(1.769,.426),(1.924,.427),(2.051,.439)],.010,face,.007,outward)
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
        crease = [(-2.170,.576),(-2.071,.613),(-1.659,.661),(-1.150,.713)]
        stripe(g,"dark",crease,.007,deck_surface(g,side),.003,(0,1,0))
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
    _bed(g)
    for side in (-1,1):
        _side(g,side)
    _nose(g)
    _tail(g)
