"""Marlin 07 electric counterbalance truck at the Araluz loading apron.

Static streetscape prop. The origin is at pavement level, halfway between
the skid and the tail. The truck looks down -Z. All dimensions in metres.
"""
from math import cos, sin, tau

from architecture.geometry import cross, normalized, polygon, subtract


TITLE = "Вилочный погрузчик Marlin"
CATEGORY = "Реквизит"

# Axle centre z, track half-width, tread half-width, radius, facets.
AXLES = ((-.043, .512, .116, .326, 24), (1.355, .474, .098, .264, 20))
SKID = -1.383
TINES = (-.279, .279)


def _paint(m):
    return {key: m.mat("Marlin " + name, colour, rough, metal, glow, finish=finish)
            for key, name, colour, rough, metal, glow, finish in (
        ("cab", "saffron enamel", "#f7ab2c", .39, .24, 0, None),
        ("low", "port orange powder coat", "#dc5c24", .47, .24, 0, None),
        ("iron", "black mast steel", "#202933", .48, .48, 0, None),
        ("cast", "blue iron castings", "#52616a", .53, .58, 0, None),
        ("rod", "turned contact metal", "#b8c5c6", .25, .75, 0, None),
        ("boot", "solid rubber", "#171b21", .87, .01, 0, None),
        ("trim", "charcoal vinyl", "#34414c", .69, .04, 0, None),
        ("amber", "amber lens", "#ff8c17", .21, .08, .57, None),
        ("red", "red lens", "#eb4132", .23, .09, .27, None),
        ("opal", "opal lens and stencil", "#fff5d5", .34, .05, .18, None),
        ("oak", "pallet runners", "#b17849", .80, 0, 0, "wood"),
        ("ply", "plywood", "#e3bb87", .69, 0, 0, "wood"),
        ("sea", "teal webbing", "#0c7980", .59, .08, 0, None),
    )}


def _side(m, mat, zy, a, b):
    """Press a side profile between two X planes."""
    ring, cap = polygon(zy)
    low, high = ([(x, y, z) for z, y in ring] for x in sorted((a, b)))
    for i, j, k in cap:
        m.tri(mat, low[i], low[j], low[k])
        m.tri(mat, high[k], high[j], high[i])
    for i in range(len(ring)):
        m.quad(mat, high[i-1], high[i], low[i], low[i-1])


def _loft(m, mat, levels, steps=3, x=0):
    """Rounded plan sections. The two radii distinguish nose and tail."""
    rings = []
    for y, w, front, rear, r0, r1 in levels:
        ring = []
        for k, (dx, dz, r) in enumerate(((w-r0, front+r0, r0), (w-r1, rear-r1, r1),
                                        (r1-w, rear-r1, r1), (r0-w, front+r0, r0))):
            for i in range(steps+1):
                a = tau * (k-1+i/steps) / 4
                ring.append((x+dx+r*cos(a), y, dz+r*sin(a)))
        rings.append(ring)
    m._face(mat, rings[0])
    for low, high in zip(rings, rings[1:]):
        for i in range(len(low)):
            m.quad(mat, low[i-1], high[i-1], high[i], low[i])
    m._face(mat, rings[-1][::-1])


def _pipe(m, mat, path, r, sides=8, loop=False):
    """Transport a round section around handgrips, hydraulic lines and rims."""
    rings = []
    seed = (1, 0, 0)
    for i, p in enumerate(path):
        a = path[i-1] if i or loop else p
        b = path[(i+1) % len(path)] if i+1 < len(path) or loop else p
        if a == p or b == p:
            axis = normalized(subtract(b, a))
        else:
            u, v = normalized(subtract(p, a)), normalized(subtract(b, p))
            axis = normalized(tuple(c+d for c, d in zip(u, v)))
        if abs(sum(x*y for x, y in zip(axis, seed))) > .96:
            seed = (0, 1, 0) if abs(axis[1]) < .9 else (0, 0, 1)
        across = normalized(cross(axis, seed))
        seed = cross(across, axis)
        normals = [tuple(x*cos(tau*j/sides)+y*sin(tau*j/sides) for x, y in zip(seed, across))
                   for j in range(sides)]
        rings.append(([tuple(x+r*y for x, y in zip(p, v)) for v in normals], normals))
    if loop:
        rings.append(rings[0])
    else:
        m._face(mat, rings[0][0][::-1])
        m._face(mat, rings[-1][0])
    for (a, na), (b, nb) in zip(rings, rings[1:]):
        for i in range(sides):
            m._face(mat, (a[i-1], a[i], b[i], b[i-1]), normals=(na[i-1], na[i], nb[i], nb[i-1]))


def _truck(m, p):
    gold, orange, iron, cast, rim = (p[k] for k in ("cab", "low", "iron", "cast", "rod"))
    # Main beam and battery tray. The low toe step sits between the two arches.
    m.box(iron, (0, .307, .616), (.774, .338, 2.012))
    m.box(cast, (0, .452, .229), (.772, .068, .718))
    m.box(p["boot"], (0, .490, .238), (.760, .021, .599))
    for sign in (-1, 1):
        _side(m, orange, [(.332,.161),(.987,.161),(1.015,.240),(1.012,.393),
                          (.546,.402),(.501,.339),(.306,.339)], sign*.36, sign*.568)
        m.box(iron, (sign*.534, .315, .424), (.192, .055, .218))
        for i in range(5):
            m.box(cast, (sign*(.480+i*.033), .344, .423), (.017, .013, .193))
        m.box(rim, (sign*.626, .323, .424), (.016, .019, .193))
        m.box(iron, (sign*.451, .414, .419), (.18, .135, .227))
        m.box(iron, (sign*.480, .478, .431), (.156, .034, .231))
        for k in range(3):
            m.box(cast, (sign*(.471+.031*k), .496, .433), (.016, .012, .211))
        # Rolled front mudguard. The lip sits outside the tyre's swept radius.
        arch = [(-.397,.382),(-.415,.435),(-.364,.603),(-.212,.711),(.110,.738),
                (.233,.673),(.337,.496),(.333,.329),(.305,.356),(.274,.503),
                (.177,.613),(.056,.675),(-.116,.682),(-.259,.612),(-.357,.498)]
        _side(m, gold, arch, sign*.346, sign*.637)
        _side(m, iron, [(-.398,.376),(-.365,.503),(-.260,.616),(-.115,.686),
                        (.056,.678),(.181,.616),(.279,.505),(.309,.353),
                        (.292,.353),(.261,.498),(.168,.602),(.052,.660),
                        (-.112,.667),(-.247,.596),(-.346,.493),(-.381,.366)],
              sign*.582, sign*.638)
        m.box(iron, (sign*.362, .535, -.143), (.064, .336, .245))
        m.box(p["amber"], (sign*.641, .658, -.075), (.013, .037, .127))
        # The lower sill wraps around the rear axle, leaving room for steering.
        _side(m, gold, [(.533,.331),(.568,.217),(.984,.217),(1.036,.328),
                        (1.062,.423),(1.174,.543),(1.303,.591),(.551,.627)],
              sign*.352, sign*.579)
        _side(m, iron, [(.600,.304),(.975,.304),(1.016,.364),(.600,.364)],
              sign*.576, sign*.585)
        for k in range(4):
            m.box(cast, (sign*.587, .335, .677+.075*k), (.008, .041, .015))
        m.box(p["opal"], (sign*.583, .255, .791), (.01,.021,.162))

    # Short rounded tail sweeps clear of both small wheels.
    _loft(m, iron, [(.156,.445,1.634,1.819,.032,.142),
                    (.199,.491,1.633,1.880,.043,.178),
                    (.374,.510,1.627,1.900,.039,.203)], 4)
    _loft(m, orange, [(.366,.508,1.628,1.893,.034,.189),
                      (.435,.54,1.613,1.894,.04,.205),
                      (.556,.571,1.549,1.885,.056,.231),
                      (.611,.591,1.353,1.873,.07,.224)], 4)
    _loft(m, gold, [(.559,.567,.526,1.859,.051,.23),
                    (.594,.609,.511,1.880,.062,.249),
                    (.820,.609,.520,1.866,.077,.263),
                    (.894,.585,.533,1.835,.077,.257),
                    (.923,.557,.558,1.794,.073,.247)], 4)
    _loft(m, iron, [(.917,.553,.546,1.783,.079,.236),
                    (.944,.554,.544,1.784,.079,.236),
                    (.976,.523,.555,1.744,.083,.231)])
    _loft(m, cast, [(.974,.503,1.121,1.729,.052,.198),
                    (.992,.481,1.142,1.710,.052,.177)])
    # Cooling grille behind the operator.
    m.box(iron, (0,.993,1.455), (.645,.013,.291))
    for i in range(8):
        m.box(p["trim"], (0,1.002,1.335+i*.034), (.614,.015,.013))
    m.box(iron, (0,.711,1.872), (.68,.213,.04))
    for k in range(4):
        m.box(cast, (0,.658+.035*k,1.893), (.429,.012,.014))
    m.box(p["boot"], (0,.291,1.889), (.211,.121,.020))
    m.box(cast, (0,.313,1.898), (.164,.027,.014))
    for sign in (-1, 1):
        # Paired rear combination lamps and a legible fleet number on the flanks.
        m.box(p["red"], (sign*.295,.733,1.895), (.069,.110,.015))
        m.box(p["amber"], (sign*.295,.661,1.895), (.069,.027,.016))
        _side(m, iron, [(.674,.619),(1.131,.619),(1.211,.773),(.754,.773)],
              sign*.606, sign*.615)
        _side(m, orange, [(.650,.62),(.667,.62),(.747,.773),(.730,.773)],
              sign*.605,sign*.616)
        m.sign("MARLIN 07", (sign*.618,.695,.945), .374,.095,-90*sign,"#fff0c8")
        _side(m, orange, [(1.224,.629),(1.462,.629),(1.547,.773),(1.306,.773)],
              sign*.605, sign*.615)
        for j in range(3):
            z = 1.270+j*.065
            _side(m, iron, [(z,.656),(z+.026,.656),(z+.078,.747),(z+.052,.747)],
                  sign*.614, sign*.619)
        m.box(iron, (sign*.606,.842,1.164), (.022,.036,.088))
        m.box(rim, (sign*.619,.842,1.164), (.01,.016,.06))


def _wheel(m, p, sign, z, offset, w, radius, count):
    """Turn a tyre, its bead and recessed split rim as one continuous section."""
    y = radius*cos(tau/(2*count))
    axis = [tau*(i+.5)/count for i in range(count)]
    # Offset from tyre centre in half-widths, radius fraction, finish to next ring.
    profile = [(-.93,.48,"boot"),(-1,.78,"boot"),(-.83,.96,"boot"),
               (-.64,1,"boot"),(.63,1,"boot"),(.86,.95,"boot"),
               (1,.82,"boot"),(1,.62,"boot"),(.94,.555,"cast"),
               (1.013,.55,"rod"),(1.014,.487,"cast"),(.805,.455,"iron"),
               (.805,.342,"cab"),(.869,.296,"cab"),(.884,.172,"cast"),
               (1.12,.148,"iron")]
    rings = [[(sign*(offset+d*w), y+radius*r*cos(a), z+radius*r*sin(a)) for a in axis]
             for d, r, _ in profile]
    m._face(p["iron"], rings[0][::-sign])
    m._face(p["cast"], rings[-1][::sign])
    for (_, _, mat), a, b in zip(profile, rings, rings[1:]):
        for i in range(count):
            face = (a[i-1], a[i], b[i], b[i-1])
            m._face(p[mat], face[::sign])
    # Chevrons lie just above the flats of the solid tread. The bottom
    # flat is left uncut so the whole contact patch rests on the pavement.
    for i in range(count):
        if i == count//2:
            continue
        a = tau*i/count
        def slot(k, shift):
            return (sign*(offset+k*w), y+(y+.0009)*cos(a)-shift*sin(a),
                    z+(y+.0009)*sin(a)+shift*cos(a))
        for edge in (-1, 1):
            band = (slot(0,-.013),slot(0,-.002),slot(.622*edge,.012),slot(.622*edge,.001))
            m._face(p["trim"], band[::sign*edge])
    for i in range(6):
        a = tau*i/6
        cy, cz = y+.242*radius*cos(a), z+.242*radius*sin(a)
        # Recessed faces leave the hub centre proud of the hex nuts.
        section = [(cz+.014*sin(tau*j/6), cy+.014*cos(tau*j/6)) for j in range(6)]
        _side(m, p["rod"], section, sign*(offset+w*.87), sign*(offset+w*1.014))


def _axles(m, p):
    for axle in AXLES:
        z, offset, w, radius, count = axle
        y = radius*cos(tau/(2*count))
        _pipe(m, p["iron"], [(-offset,y,z),(offset,y,z)], .09, 10)
        for side in (-1, 1):
            _wheel(m, p, side, *axle)


def _cockpit(m, p):
    iron, boot, vinyl, cast, rod = (p[k] for k in ("iron","boot","trim","cast","rod"))
    # Seat base slides on a pair of steel rails over the battery hatch.
    for s in (-1, 1):
        m.box(cast, (s*.165,.979,.823), (.051,.044,.439))
        m.box(boot, (s*.165,1.005,.838), (.038,.02,.398))
    _loft(m, boot, [(1.009,.231,.596,1.089,.046,.057),
                   (1.046,.269,.568,1.092,.078,.051),
                   (1.088,.259,.57,1.078,.075,.059)], 2)
    _loft(m, vinyl, [(1.084,.238,.595,1.024,.055,.045),
                    (1.110,.214,.618,1.013,.061,.037)], 2)
    _side(m, boot, [(.972,1.078),(1.057,1.042),(1.147,1.429),(1.138,1.550),
                    (1.057,1.567),(1.026,1.491),(1.020,1.336)], -.23,.23)
    _side(m, vinyl, [(.952,1.096),(1.038,1.132),(1.086,1.516),(1.049,1.552),
                     (1.009,1.484),(.995,1.343),(.941,1.196)], -.181,.181)
    for s in (-1, 1):
        _side(m, vinyl, [(.972,1.083),(1.047,1.097),(1.112,1.473),
                         (1.02,1.474),(.955,1.345),(.918,1.180)],
              s*.178,s*.241)
        m.box(boot, (s*.259,1.128,.896), (.042,.129,.054))
        m.box(p["red"], (s*.259,1.190,.89), (.035,.02,.038))
    m.box(cast, (.296,1.12,.975), (.038,.281,.071))
    _loft(m, boot, [(1.234,.053,.669,1.028,.028,.033),
                   (1.292,.056,.676,1.008,.034,.039),
                   (1.310,.042,.694,.997,.026,.030)], 2, .297)
    # Open footwell with a suspended brake and accelerator.
    _side(m, iron, [(-.322,.451),(.013,.456),(-.019,.823),(-.079,.998),
                    (-.294,.945)], -.379,.379)
    _loft(m, vinyl, [(.861,.377,-.271,.061,.065,.043),
                    (.947,.402,-.288,.085,.054,.064),
                    (1.015,.362,-.246,.041,.067,.053)], 2)
    for x, w in ((-.144,.128),(.094,.071)):
        m.beam(cast, (x,.504,.063),(x,.607,.143),.024)
        m.beam(boot, (x,.638,.115),(x,.558,.181),w,.023)
        for j in range(3):
            m.box(vinyl,(x,.628-j*.02,.144+j*.017),(w*.8,.012,.014))
    # Steering axis tips toward the driver. Spokes and spinner meet its rim.
    def wheel(u, v, t=0):
        return -.077+u, 1.235-v*.493+t*.870, .329+v*.870+t*.493

    _pipe(m, iron, [(-.077,.539,-.068),wheel(0,0,-.04)], .049, 10)
    _pipe(m, boot, [wheel(0,0,-.194),wheel(0,0,-.052)], .065, 9)
    _pipe(m, cast, [wheel(0,0,-.057),wheel(0,0,.022)], .069, 10)
    _pipe(m, boot, [wheel(0,0,.019),wheel(0,0,.03)], .051, 10)
    for i in range(3):
        a = tau*(i+.75)/3
        m.beam(iron,wheel(0,0,-.018),wheel(.177*cos(a),.177*sin(a)),.03,.024)
    _pipe(m, boot, [wheel(.177*cos(tau*i/20),.177*sin(tau*i/20)) for i in range(20)],
          .017, 7, True)
    _pipe(m, cast, [wheel(-.177,0),wheel(-.177,0,.038)], .012, 6)
    _pipe(m, boot, [wheel(-.177,0,.032),wheel(-.177,0,.074)], .026, 8)
    # Meter hood and charge gauge, angled toward the operator.
    m.box(iron,(.205,1.019,-.015),(.212,.108,.13))
    m.box(p["sea"],(.199,1.031,.053),(.147,.044,.009))
    for j in range(5):
        m.box(p["opal"],(.147+j*.022,1.031,.06),(.013,.022,.005))
    # Three hydraulic spools on the right, with a bright tip for lift.
    m.box(cast,(.314,.833,.165),(.254,.189,.218))
    m.box(iron,(.31,.929,.164),(.235,.024,.20))
    for i in range(3):
        x, y = .233+.077*i, 1.217-i*.044
        m.cyl(boot,(x,.963,.158),.035,.051,8,.021)
        m.beam(rod,(x,.981,.157),(x,y,.296),.019)
        _pipe(m, p["low"] if not i else boot, [(x,y-.031,.275),(x,y+.027,.311)],.03,7)


def _guard(m, p):
    gold, iron, cast, rim = (p[k] for k in ("cab","iron","cast","rod"))
    for s in (-1, 1):
        x = .512*s
        # The sloping pillars leave a clear entry just ahead of the battery lid.
        m.beam(iron,(x,.707,.029),(x,2.127,.194),.074,.089)
        m.beam(iron,(x,.932,1.273),(x,2.126,1.174),.076,.103)
        m.box(cast,(x,.753,.033),(.096,.079,.115))
        m.box(cast,(x,.982,1.269),(.089,.078,.131))
        _side(m, iron, [(.132,1.869),(.157,2.133),(.414,2.118)],x-.03,x+.03)
        _side(m, iron, [(1.018,2.107),(1.207,1.904),(1.208,2.129)],x-.029,x+.029)
        m.box(iron,(x,2.122,.681),(.097,.096,1.24))
        m.box(gold,(x,2.18,.681),(.096,.02,1.232))
        # A step handle and an outboard mirror on each A-pillar.
        _pipe(m, gold, [(x,1.012,.077),(x,1.057,.184),(x,1.103,.205),
                        (x,1.422,.246),(x,1.458,.236),(x,1.481,.207),(x,1.498,.119)], .017,7)
        m.beam(iron,(x,1.714,.146),(.637*s,1.802,.107),.023)
        m.box(iron,(s*.64,1.829,.112),(.115,.166,.041),-19*s)
        m.box(rim,(s*.632,1.829,.134),(.095,.146,.012),-19*s)
        # Work light, lens ribs and amber corner marker.
        m.box(iron,(s*.518,2.014,.125),(.196,.118,.103))
        m.box(cast,(s*.503,2.015,.071),(.144,.102,.016))
        m.box(p["opal"],(s*.503,2.015,.058),(.129,.078,.016))
        m.box(p["amber"],(s*.595,2.014,.067),(.031,.091,.022))
        for j in (-1,1):
            m.box(rim,(s*.503,2.015+.017*j,.048),(.121,.004,.006))
        m.box(p["red"],(x,2.122,1.306),(.079,.045,.02))
    for z in (.14,1.239):
        m.box(iron,(0,2.119,z),(.969,.087,.113))
    # Rolled overhead slats preserve the driver's sight line to the forks.
    for i in range(-3,4):
        m.box(cast,(i*.128,2.133,.685),(.064,.046,1.04))
    m.box(gold,(0,2.161,1.214),(.935,.024,.153))
    m.box(gold,(0,2.161,.146),(.94,.024,.163))
    m.box(iron,(0,2.031,1.244),(.325,.093,.092))
    m.box(p["opal"],(0,2.032,1.289),(.178,.057,.014))
    for mat,h,r,dy,t in ((iron,2.185,.071,.036,.071),(p["amber"],2.244,.063,.084,.055),
                         (p["amber"],2.297,.055,.022,.038),(rim,2.309,.034,.006,.034)):
        m.cyl(mat,(.342,h,1.216),r,dy,12,t)


def _equipment(m, p):
    """High-visibility tail, aft safety bottle and front rail markings."""
    black, iron, rod, gold = (p[k] for k in ("boot", "iron", "rod", "cab"))
    for s in (-1, 1):
        # Yellow service chevrons cut into the dark counterweight bumper.
        for j in range(2):
            x = s*(.137+j*.069)
            m.profile(gold, [(x,.250),(x+.032*s,.250),
                             (x+.071*s,.341),(x+.039*s,.341)], 1.896,1.903)
        # Gasket around the steering wheel arch and its small orange eyebrow.
        _side(m, iron, [(1.085,.417),(1.185,.532),(1.32,.585),(1.479,.554),
                        (1.617,.441),(1.591,.433),(1.462,.526),(1.322,.555),
                        (1.2,.512),(1.097,.401)], s*.348,s*.585)
        m.box(p["low"],(s*.610,.609,1.367),(.008,.025,.201))
        # The two shape-coded safety marks are visible from either aisle.
        m.box(p["opal"],(s*.425,1.194,-.465),(.011,.148,.083))
        for i in range(3):
            m.box(iron,(s*.431,1.15+.021*i,-.467),(.005,.007,.057))
        m.box(p["low"],(s*.431,1.235,-.465),(.005,.032,.056))
        m.box(iron,(s*.437,.659,-.49),(.053,.108,.096))
        _pipe(m,rod,[(s*.453,.659,-.49),(s*.471,.659,-.49)],.026,7)
    m.box(iron,(0,.498,1.876),(.372,.098,.039))
    m.sign("MARLIN 07",(0,.498,1.898),.301,.071,180,"#fff0c8")

    # A retaining band and two brackets tie the bottle to the left rear post.
    x, z = -.405, 1.356
    for mat,h,r,dy,t in ((black,1.031,.066,.056,.069),(p["low"],1.209,.067,.312,.067),
                         (p["low"],1.392,.067,.056,.022),(rod,1.433,.021,.033,.021)):
        m.cyl(mat,(x,h,z),r,dy,14,t)
    for h in (1.101,1.316):
        m.cyl(iron,(x,h,z),.072,.027,14)
        m.beam(iron,(-.514,h,1.243),(x,h,z),.029,.064)
    m.box(iron,(x,1.466,z),(.054,.047,.046))
    m.beam(p["red"],(x-.09,1.502,z),(x+.017,1.471,z),.017)
    m.beam(iron,(x-.084,1.456,z),(x,1.461,z),.014)
    _pipe(m,black,[(x,1.453,z),(x+.057,1.462,z),(x+.09,1.429,z),
                   (x+.105,1.356,z),(x+.099,1.243,z)],.009,6)
    m.cyl(black,(x+.098,1.206,z),.021,.096,8,.014)
    m.box(p["opal"],(x,1.215,z+.064),(.076,.124,.011))
    m.box(p["red"],(x,1.254,z+.071),(.064,.021,.008))
    for k in range(3):
        m.box(iron,(x,1.19+.015*k,z+.071),(.052,.006,.007))


def _mast(m, p):
    iron, boot, cast, chrome, gold = (p[k] for k in ("iron","boot","cast","rod","cab"))
    # Nested opposed channels. The unpainted running faces catch the sun.
    for s in (-1,1):
        x = .403*s
        m.box(iron,(x,1.149,-.468),(.038,2.012,.168))
        for z in (-.545,-.392):
            m.box(iron,(s*.377,1.149,z),(.103,2.023,.031))
        m.box(cast,(s*.357,1.173,-.519),(.034,1.988,.023))
        m.box(iron,(s*.308,1.187,-.544),(.049,2.049,.16))
        m.box(iron,(s*.306,1.173,-.611),(.097,2.071,.021))
        m.box(chrome,(s*.288,1.179,-.625),(.023,2.056,.011))
        m.box(p["low"],(s*.426,1.544,-.467),(.012,.111,.094))
        # Twin lift rams and plated piston rods. The return hoses double
        # back over sheaves and descend behind the carriage.
        x = .219*s
        m.cyl(cast,(x,.705,-.462),.055,1.101,10)
        m.cyl(iron,(x,1.238,-.462),.062,.085,10)
        m.cyl(chrome,(x,1.583,-.462),.033,.697,10)
        m.box(iron,(x,1.936,-.465),(.073,.10,.118))
        _pipe(m, cast, [(x-.046,1.996,-.469),(x+.046,1.996,-.469)],.082,14)
        _pipe(m, chrome, [(x-.054,1.996,-.469),(x+.054,1.996,-.469)],.028,9)
        loop = [(x,.561,-.371),(x,1.995,-.371)]
        loop.extend((x,1.996+.096*sin(tau*i/12),-.469+.096*cos(tau*i/12)) for i in range(1,7))
        _pipe(m, boot, loop+[(x,.69,-.565),(x,.644,-.584),(x,.607,-.63),(x,.586,-.657)], .018, 6)
        _pipe(m, boot, [(x,1.19,-.449),(x-.064*s,1.141,-.416),
                        (x-.087*s,1.072,-.452),(x-.095*s,.493,-.449),
                        (x-.095*s,.391,-.415),(x-.095*s,.361,-.26)], .012, 6)
        # Tilt clevis and cylinder bridging the lower frame and mast.
        x = .340*s
        _pipe(m, cast, [(.299*s,.304,-.428),(.457*s,.304,-.428)],.084,10)
        _pipe(m, chrome, [(.446*s,.304,-.428),(.466*s,.304,-.428)],.041,8)
        m.box(iron,(x,.314,-.348),(.105,.146,.253))
        _pipe(m, cast, [(x,.725,-.156),(x,.927,-.296)], .04)
        _pipe(m, chrome, [(x,.915,-.286),(x,1.074,-.404)], .022)
        m.box(iron,(x,1.074,-.413),(.113,.084,.079))
        # Cargo backrest posts and guide rollers behind the load.
        m.box(iron,(s*.519,.744,-.676),(.049,.938,.058))
        for y in (.238,.533):
            _pipe(m, cast, [(s*.313,y,-.619),(s*.409,y,-.619)],.064,8)
        # Each blade has a thin forged tip, thick heel and short hooked shank.
        x = TINES[0 if s < 0 else 1]
        tine = [(-1.872,.068),(-1.537,.042),(-.794,.042),(-.746,.053),
                (-.726,.093),(-.726,.614),(-.779,.614),(-.794,.127),
                (-.806,.104),(-.838,.091),(-1.718,.091),(-1.872,.083)]
        _side(m, cast, tine, x-.059, x+.059)
        m.box(chrome,(x,.092,-1.314),(.093,.003,.778))
        m.box(iron,(x,.604,-.721),(.132,.067,.142))
        m.box(gold,(x,.644,-.714),(.063,.023,.067))
        m.box(iron,(x,.201,-.718),(.131,.064,.125))
        m.box(iron,(x,.371,-.747),(.09,.353,.054))
    m.box(iron,(0,.211,-.481),(.808,.109,.131))
    m.box(iron,(0,.564,-.395),(.786,.075,.069))
    m.box(iron,(0,2.128,-.463),(.846,.105,.17))
    m.box(iron,(0,2.172,-.579),(.724,.083,.086))
    m.box(p["cab"],(0,2.173,-.627),(.343,.047,.015))
    for z,h in ((-.676,.239),(-.675,.538)):
        m.box(iron,(0,h,z),(1.075,.101,.102))
    for j in range(-4,5):
        m.box(iron,(j*.106,.884,-.672),(.019,.625,.032))
    m.box(iron,(0,1.196,-.676),(1.083,.053,.061))
    m.box(gold,(0,1.227,-.676),(1.077,.018,.062))
    for s in (-1,1):
        m.box(p["opal"],(.435*s,1.202,-.708),(.104,.022,.006))


def _cargo(m,p):
    wood, ply, band, cast, metal = (p[k] for k in ("oak","ply","sea","cast","rod"))
    # Three bottom runners rest on the ground. The two open pockets span
    # y=.024..112. The fork tips stop 28 mm inside the front of the skid.
    for x in (-.516,0,.516):
        m.box(wood,(x,.012,SKID),(.126,.024,1.034))
        for dz in (-.449,0,.449):
            m.box(wood,(x,.068,SKID+dz),(.113,.088,.126))
    for dz in (-.449,0,.449):
        m.box(ply,(0,.123,SKID+dz),(1.17,.022,.132))
    for i in range(-3,4):
        m.box(wood if i%2 else ply,(i*.169,.144,SKID),(.156,.020,1.034))

    # Weather-resistant plywood chest with solid stiles and battened sides.
    m.box(ply,(0,.508,SKID),(1.012,.708,.897))
    for s in (-1,1):
        m.box(wood,(s*.494,.507,SKID-.427),(.071,.703,.074))
        m.box(wood,(s*.494,.507,SKID+.427),(.071,.703,.074))
        for y in (.194,.821):
            m.box(wood,(s*.518,y,SKID),(.033,.077,.914))
            m.box(wood,(0,y,SKID+.455*s),(.986,.077,.021))
        m.box(wood,(s*.517,.508,SKID),(.029,.554,.061))
        for direction in (-1,1):
            a = (s*.52,.24,SKID+direction*.039)
            b = (s*.52,.774,SKID+direction*.369)
            m.beam(wood,a,b,.032,.066)
        # Riveted corner guards, folded around both faces at the ends.
        for f in (-1,1):
            for h in (.2,.818):
                m.box(cast,(s*.535,h,SKID+f*.413),(.012,.084,.106))
                m.box(cast,(s*.492,h,SKID+f*.467),(.092,.087,.011))
                m.box(metal,(s*.543,h,SKID+f*.391),(.007,.017,.017))
                m.box(metal,(s*.467,h,SKID+f*.474),(.017,.017,.006))

    # Corner protectors hold the two webbing loops clear of the cargo edges.
    # Both straps pass UNDER the transverse boards but ABOVE the fork irons.
    for x in (-.386,.386):
        m.box(band,(x,.109,SKID),(.043,.006,1.040))
        m.box(band,(x,.874,SKID),(.044,.008,.947))
        for s in (-1,1):
            m.box(cast,(x,.865,SKID+s*.434),(.076,.01,.068))
            m.box(cast,(x,.85,SKID+s*.467),(.073,.037,.006))
            m.box(band,(x,.135,SKID+s*.518),(.041,.054,.008))
            m.beam(band,(x,.158,SKID+s*.518),(x,.213,SKID+s*.473),.042,.008)
            m.box(band,(x,.54,SKID+s*.473),(.043,.666,.008))
        m.box(metal,(x,.367,SKID-.482),(.077,.086,.02))
        m.box(cast,(x,.372,SKID-.494),(.06,.046,.008))
        m.box(band,(x,.367,SKID-.500),(.042,.023,.007))
        m.box(metal,(x,.381,SKID-.506),(.066,.011,.008))
    # Export stencil and pilotage pennant match the Araluz containers.
    m.box(band,(0,.626,SKID-.452),(.642,.169,.012))
    m.sign("ARALUZ",(-.071,.628,SKID-.461),.431,.115,0,"#fff0c8")
    for j,k in enumerate(("red","opal")):
        x = .182+.059*j
        m.quad(p[k],(x,.571,SKID-.461),(x-.024,.681,SKID-.461),
               (x+.014,.681,SKID-.461),(x+.038,.571,SKID-.461))
    # Consignment docket and a pair of up arrows stamped on the front.
    z = SKID-.452
    m.box(p["opal"],(.137,.369,z),(.306,.186,.011))
    for i in range(4):
        m.box(cast,(.117,.434-i*.016,z-.007),(.231-.029*(i%3),.007,.004))
    for i in range(16):
        m.box(p["iron"],(.020+.015*i,.321,z-.007),(.005+.003*(i%3),.046,.004))
    for x in (-.273,-.172):
        m.profile(p["iron"],[(x-.012,.322),(x+.012,.322),(x+.012,.411),
                              (x+.039,.411),(x,.466),(x-.039,.411),(x-.012,.411)],
                  z-.007,z+.005)
    m.box(p["iron"],(-.222,.304,z),(.186,.018,.01))
    # The lid is closed with a third seam, visible from high quays.
    m.box(wood,(0,.863,SKID),(.032,.009,.883))
    for s in (-1,1):
        m.box(wood,(s*.189,.863,SKID),(.006,.006,.875))
    m.box(band,(.196,.87,SKID-.208),(.192,.008,.226))
    m.box(p["opal"],(.196,.875,SKID-.20),(.151,.003,.149))
    for i in range(4):
        m.box(cast,(.187,.877,SKID-.245+.019*i),(.111,.003,.008))


def build(m):
    p = _paint(m)
    _truck(m,p)
    _axles(m,p)
    _cockpit(m,p)
    _guard(m,p)
    _equipment(m,p)
    _mast(m,p)
    _cargo(m,p)


def _collision():
    # Keep the sides of the cab and the space between the mast channels open.
    boxes = []
    def block(x, half, bottom, top, front, rear):
        center = (x, (bottom+top)/2, (front+rear)/2)
        size = (half*2, top-bottom, rear-front)
        boxes.append((tuple(round(v,5) for v in center), tuple(round(v,5) for v in size), 0))

    # The skid and its load share a solid footprint below ankle height.
    block(0,.583,0,.154,-1.899,-.867)
    block(0,.536,.154,.875,-1.894,-.913)
    block(0,.537,.195,1.229,-.706,-.625)
    block(0,.432,.144,.61,-.646,-.32)
    block(0,.417,2.079,2.211,-.629,-.39)
    for s, tine in zip((-1,1), TINES):
        block(tine,.059,.044,.092,-.923,-.747)
        block(tine,.061,.084,.625,-.791,-.713)
        block(s*.296,.127,.584,2.133,-.619,-.385)
    # Footwell and axle pads, distinct from the upper body over the rear wheels.
    block(0,.387,.136,.502,-.389,1.628)
    block(0,.397,.462,1.036,-.318,.138)
    block(0,.572,.164,.593,.534,1.022)
    block(0,.605,.565,.927,.531,1.696)
    block(0,.539,.915,.988,.550,1.742)
    block(0,.532,.175,.835,1.627,1.787)
    block(0,.413,.194,.892,1.769,1.873)
    block(0,.312,.219,.802,1.857,1.9)
    for s in (-1,1):
        block(.51*s,.12,0,.611,-.335,.247)
        block(.51*s,.123,.418,.715,-.384,.303)
        block(.478*s,.093,0,.510,1.118,1.594)
        block(.50*s,.122,.210,.495,.303,.552)
        for j in range(2):
            z = .070+j*.082
            block(s*.512,.051,.714+j*.695,1.414+j*.695,z-.073,z+.110)
        block(s*.512,.043,.963,2.125,1.145,1.302)
        block(s*.64,.059,1.747,1.908,.078,.152)
    block(0,.256,.985,1.154,.592,1.083)
    block(0,.239,1.108,1.537,.964,1.127)
    block(-.404,.071,1.012,1.465,1.272,1.423)
    block(-.077,.181,1.027,1.312,.029,.505)
    block(.315,.110,.764,1.223,.075,.306)
    block(.293,.056,1.061,1.299,.689,1.026)
    block(0,.568,2.041,2.178,.073,1.296)
    block(.342,.064,2.173,2.31,1.156,1.277)
    return boxes


COLLIDERS = _collision()
