"""Harbor Parcel Van. High-roof coastal courier with pressed steel cargo doors."""
from math import hypot, pi, sin

from geometry import Profile, clamp, divisions, lerp, parametric, samples, smooth


SPEC = dict(
    id="harbor_van", name="Harbor Parcel Van", category="van",
    length=5.84, width=2.06, height=2.59, radius=.354, tire=.224,
    axles=(-1.78, 1.77), rim=(8, .643, "steel"), paint="#e0e7e0",
    accent="#087c80", trim="#506463", clearance=.229, arch_material="dark",
    seats=(-1.205,), doors=(-2.127, -.731), pillars=(), side_glass_end=-.907,
    windshield_end=-1.602, rear_glass_start=-.482,
    front_plate_y=.647, rear_plate_y=.459, plate_text="HBR518",
    body=[
        (-2.84, .910, .998, 1.047), (-2.76, .949, 1.046, 1.074),
        (-2.54, .994, 1.148, 1.134), (-2.28, 1.012, 1.209, 1.241),
        (-1.78, 1.026, 1.224, 1.259), (-1.23, 1.018, 1.209, 1.250),
        (-.73, 1.014, 1.217, 1.246), (-.46, 1.019, 1.224, 1.254),
        (.77, 1.018, 1.226, 1.251), (1.77, 1.030, 1.231, 1.256),
        (2.43, 1.017, 1.229, 1.254), (2.68, 1.007, 1.214, 1.245),
        (2.83, .989, 1.183, 1.221),
    ],
    cabin=[
        (-2.281, 1.216, 1.234, .928, .917),
        (-2.118, 1.217, 1.494, .952, .918),
        (-1.814, 1.219, 1.947, .960, .909),
        (-1.602, 1.218, 2.158, .962, .899),
        (-1.368, 1.213, 2.173, .959, .899),
        (-.835, 1.219, 2.177, .956, .904),
        (-.572, 1.223, 2.168, .959, .901),
        (-.482, 1.224, 1.246, .958, .952),
    ],
)

# Centre height, gutter half-width and roll to the eave. The cap grows out of
# the windscreen header and the steel side descends onto the shoulder at the B-pillar.
ROOF = Profile([
    (-1.602, 2.158, .899, .063), (-1.51, 2.286, .898, .082),
    (-1.28, 2.476, .889, .109), (-1.03, 2.551, .892, .116),
    (-.67, 2.580, .899, .118), (.49, 2.587, .907, .120),
    (1.65, 2.583, .908, .118), (2.46, 2.566, .899, .116),
    (2.71, 2.548, .885, .113), (2.83, 2.506, .863, .105),
])
PRESSINGS = ((-.510, .813), (.929, 2.618))
TEAL_SHADOW = "#105b65"
TEAL_LIGHT = "#49aaa7"


def _tail_z(g, x, y):
    return g.end_point(1, x, y)[2] - .037 * smooth(1.23, 2.54, y)


def _plan_z(g, z, x, y, u):
    bow = (g.cabin_top(g.header, u)[2] - g.header) * (1 - smooth(g.header, -1.33, z))
    return z + bow + (_tail_z(g, x, y) - g.rear) * smooth(g.rear - .31, g.rear, z)


def _root(g, z):
    if z < -.565:
        t = 1 - smooth(-.795, -.565, z)
        x, y, _ = g.cabin_side(z, t, 1, .003)
        return x, y
    _, y, _ = g.body(z)
    return g.side_point(z, y, 1)[0], y


def _press(z, v):
    """Signed distance to the two rounded stampings, including the draw radius."""
    for front, rear in PRESSINGS:
        if front - .03 < z < rear + .03:
            dx = abs(z - (front + rear) / 2) - (rear - front) / 2 + .090
            dy = abs(v - .523) * 1.24 - .391 + .090
            d = hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0) - .090
            return .006 * (1 - smooth(.001, .019, abs(d))) - .026 * smooth(.002, .037, -d)
    return 0


def _wall(g, side, z, v, gap=0):
    lower_x, lower_y = _root(g, z)
    peak, gutter, drop = ROOF(z)
    rise = peak - drop - lower_y
    x = lerp(lower_x, gutter, v) + .034 * sin(pi * v) * clamp(rise / .5)
    y = lower_y + rise * v
    x += _press(z, v)
    return side * (x + gap), y, _plan_z(g, z, x, y, 1)


def _roof(g, z, u, gap=0):
    peak, half, drop = ROOF(z)
    # A nearly flat cargo roof with a rolled eave that picks up a long highlight.
    power = lerp(2.6, 8, smooth(g.header, -1.30, z))
    x, y = half * u, peak - drop * abs(u) ** power
    return x, y + gap, _plan_z(g, z, x, y, u)


def _rear(g, x, y, gap=0):
    return x, y, _tail_z(g, x, y) + gap


def _skin(g):
    knots = list(ROOF.z) + [-.795, -.735, -.67, -.62, -.565]
    for a, b in PRESSINGS:
        for offset in (-.023, 0, .020, .042, .080, .14):
            knots.extend((a + offset, b - offset))
    zs = divisions(knots, .29)
    vs = [0, .09, .185, .205, .219, .240, .28, .42, .62, .75, .806, .824, .840, .863, .93, 1]
    for side in (-1, 1):
        parametric(g, "paint", zs, vs, lambda z, v: _wall(g, side, z, v), (side, 0, 0))
    us = [-1, -.969, -.922, -.84, -.70, -.48, -.25, 0, .25, .48, .70, .84, .922, .969, 1]
    parametric(g, "paint", divisions(ROOF.z, .28), us, lambda z, u: _roof(g, z, u), (0, 1, 0))

    # The unglazed rear cap meets the actual end rings, including the rolled roof corners.
    for side in (-1, 1):
        def cross_section(v, u):
            x, y, _ = _wall(g, side, g.rear, v)
            return _rear(g, x * u, y)
        parametric(g, "paint", [0, .27, .65, .90, 1], samples(0, 1, .13),
                   cross_section, (0, 0, 1))
    last = None
    gutter_y = _wall(g, 1, g.rear, 1)[1]
    for u in us:
        roof = _roof(g, g.rear, u)
        low = _rear(g, roof[0], gutter_y)
        if last:
            g.quad("paint", *last, roof, low, (0, 0, 1))
        last = low, roof
    for u in (-.70, -.35, 0, .35, .70):
        rows = [(-.72, .025), (-.56, .84), (-.38, 1), (2.16, 1), (2.36, .84), (2.48, .025)]
        last = None
        for z, fade in rows:
            row = [_roof(g, z, u + off * fade, height * fade + .001)
                   for off, height in ((-.045, 0), (-.025, .009), (.025, .009), (.045, 0))]
            if last:
                for j in range(3):
                    g.quad("paint", last[j], row[j], row[j+1], last[j+1], (0, 1, 0))
            last = row
    # A pressed bulkhead closes the cargo compartment behind the two cab seats.
    last = None
    for x in (-.898,-.777,-.62,-.54,-.48,-.41,-.24,0,.24,.41,.48,.54,.62,.777,.898):
        rise = 1 - (abs(x) / .91) ** 5
        depth = .037 * max(0, 1 - abs(abs(x) - .48) / .095)
        row = [(x,.605,-.650), (x,1.08,-.650-depth), (x,1.69,-.650-depth),
               (x,1.90+.235*rise,-.643)]
        if last:
            for j in range(3):
                g.quad("#6b7775", last[j], last[j+1], row[j+1], row[j], (0, 0, -1))
        last = row


def _patch(g, face, normal, boundary, layers):
    """Convex panel with separately finished perimeter, draw and centre."""
    u = sum(p[0] for p in boundary) / len(boundary)
    v = sum(p[1] for p in boundary) / len(boundary)
    points = []
    for p, q in zip(boundary, boundary[1:] + boundary[:1]):
        spans = max(1, round(hypot(q[0] - p[0], q[1] - p[1]) / .18))
        for i in range(spans):
            points.append((lerp(p[0], q[0], i / spans), lerp(p[1], q[1], i / spans)))
    last = None
    for scale, depth, material in layers:
        ring = [face(lerp(u, a, scale), lerp(v, b, scale), depth) for a, b in points]
        if last:
            for i, p in enumerate(ring):
                j = (i + 1) % len(ring)
                g.quad(material, last[i], last[j], ring[j], p, normal)
        last = ring
    center = face(u, v, depth)
    for i, p in enumerate(last):
        g.tri(material, center, p, last[(i + 1) % len(last)], normal)


def _ribbon(g, face, normal, material, points, width, offset):
    last = None
    for i, (a, b) in enumerate(points):
        before, after = points[max(0, i - 1)], points[min(len(points) - 1, i + 1)]
        da, db = after[0] - before[0], after[1] - before[1]
        scale = width / (2 * max(.0001, hypot(da, db)))
        row = face(a - db * scale, b + da * scale, offset), face(a + db * scale, b - da * scale, offset)
        if last:
            g.quad(material, *last, row[1], row[0], normal)
        last = row


def _parcel(g, face, normal, center_u, center_v, width, height, gap):
    # Three die-cut strokes form a folded carton with negative-space tape seams.
    panels = [
        ("accent", [(-.54,.18), (-.05,.48), (.49,.32), (.18,.13), (-.07,.20), (-.26,.08)]),
        (TEAL_SHADOW, [(-.54,.12), (-.09,-.03), (-.09,-.45), (-.54,-.22)]),
        (TEAL_LIGHT, [(-.035,-.025), (.49,.26), (.49,-.13), (-.035,-.45)]),
    ]
    for mat, poly in panels:
        coords = [(center_u + x * width, center_v + y * height) for x, y in poly]
        # The top stroke folds back on itself. Use its inside elbow as a triangle fan.
        index = 4 if mat == "accent" else 0
        coords = coords[index:] + coords[:index]
        origin = face(*coords[0], gap)
        for p, q in zip(coords[1:], coords[2:]):
            g.tri(mat, origin, face(*p, gap), face(*q, gap), normal)


def _nose(g):
    fore = (0, 0, -1)
    def front(x, y, gap):
        return g.end_point(-1, x, y, gap)
    # The bumper is drawn up at its corners to protect the vertical ends of the lamps.
    last = None
    for x in (-.871,-.81,-.71,-.56,-.39,-.18,0,.18,.39,.56,.71,.81,.871):
        a = abs(x)
        top = .588 + .16 * smooth(.48, .87, a)
        bottom = .271 + .107 * smooth(.69, .88, a)
        row = [front(x, y, d) for y, d in ((top, .004), (top-.025, .032),
               (bottom+.048, .043), (bottom, .009))]
        if last:
            for j, mat in enumerate(("carbon", "dark", "rubber")):
                g.quad(mat, last[j], last[j+1], row[j+1], row[j], fore)
        last = row
    grille = [(-.556,.864), (-.482,.927), (.482,.927), (.556,.864), (.461,.730),
              (.345,.694), (-.345,.694), (-.461,.730)]
    _patch(g, front, fore, grille, [(1,.002,"paint"),(.967,.019,"dark"),(.89,.014,"carbon"),(.82,.011,"dark")])
    for y, width in ((.766,.386),(.820,.457),(.874,.486)):
        xs = samples(-width, width, .13)
        _ribbon(g, front, fore, "carbon", [(x,y+.012*(x / width)**2) for x in xs], .025, .023)
        _ribbon(g, front, fore, "metal", [(x,y+.010+.012*(x / width)**2) for x in xs], .005, .026)
    for side in (-1, 1):
        def cheek(x, y, gap):
            return front(side*x, y, gap)
        housing = [(.464,.872),(.583,.957),(.795,.974),(.854,.953),(.866,.906),
                   (.857,.800),(.784,.786),(.615,.815),(.508,.819)]
        _patch(g, cheek, fore, housing, [(1,.003,"paint"),(.969,.018,"dark"),
               (.872,.027,"chrome"),(.80,.022,"#46545d")])
        _ribbon(g, cheek, fore, "lamp", [(.494,.880),(.595,.936),(.777,.950),(.824,.936),
                (.842,.910),(.840,.849)], .019, .040)
        for x, size in ((.618,.032),(.744,.040)):
            a = cheek(x,.875,.033)
            b = cheek(x,.875,.044)
            g.cylinder("chrome", a, b, size, 14)
            g.ellipsoid("lamp", b, (size*.74,size*.68,.008), 12, 5)
        _ribbon(g, cheek, fore, "amber", [(.840,.840),(.836,.816),(.809,.815)], .016, .038)
        vent = [(.587,.478),(.664,.548),(.777,.566),(.825,.528),(.808,.433),(.681,.417)]
        _patch(g, cheek, fore, vent, [(1,.048,"dark"),(.86,.053,"carbon"),(.74,.049,"dark")])
        _ribbon(g, cheek, fore, "lamp", [(.663,.463),(.707,.487),(.779,.491)], .011, .055)
        def bonnet(z, x, gap):
            return g.deck_point(z, side*x, gap)
        ridge = [(-2.772,.405),(-2.664,.497),(-2.539,.568),(-2.411,.618),(-2.302,.646)]
        _ribbon(g, bonnet, (0,1,0), "paint", ridge, .049, .008)
        _ribbon(g, bonnet, (0,1,0), "dark", [(z,x+.032) for z,x in ridge], .006, .004)


def _sides(g, side):
    outward = (side, 0, 0)
    def upper(z, t, gap):
        return _wall(g, side, z, t, gap)
    def lower(z, y, gap):
        return g.side_point(z, y, side, gap)
    _parcel(g, upper, outward, 1.76, .535, 1.15, .530, .0045)
    # The contrasting belt crosses the rocker swage above both tyre openings.
    last = None
    for z in divisions([-2.66,-2.55,-2.37,-1.78,-.75,.71,1.77,2.57,2.74], .21):
        start = smooth(-2.66, -2.26, z)
        y = .816 + .080 * smooth(.61, 2.74, z) + .097*(1-start)
        height = .015 + .116*start
        row = [lower(z, y, .004), lower(z, y+height, .004), lower(z,y+height+.011,.005)]
        if last:
            for j, mat in enumerate(("accent", TEAL_LIGHT)):
                g.quad(mat, last[j], row[j], row[j+1], last[j+1], outward)
        last = row
    for z in (-2.49, 2.56):
        optic = [(z-.059,.931),(z-.044,.956),(z+.044,.956),(z+.059,.940),(z+.045,.924),(z-.043,.924)]
        _patch(g, lower, outward, optic, [(1,.009,"dark"),(.86,.015,"dark"),(.72,.018,"amber")])
    for a,b in ((-1.31,-.76),(-.62,.82),(.97,1.335),(2.21,2.72)):
        path = [(z,.577+.013*smooth(1.2,2.72,z)) for z in samples(a,b,.19)]
        _ribbon(g, lower, outward, "dark", path, .089, .010)
        _ribbon(g, lower, outward, "carbon", [(z,y+.026) for z,y in path], .016, .016)
    if side != 1:
        return
    # Asymmetric kerbside opening with a travelling upper roller and a folded threshold.
    seam = [(-.574,.006),(-.573,.23),(-.567,.62),(-.541,.849),(-.479,.923),
            (-.344,.946),(.641,.945),(.768,.933),(.841,.887),(.863,.770),(.865,.36),(.865,.006)]
    _ribbon(g, upper, outward, "dark", seam, .010, .004)
    for z in (-.574,.865):
        _ribbon(g, lower, outward, "dark", [(z,.345),(z,.53),(z,.89),(z,1.074),(z,1.225)], .009, .008)
    zpath = [.847,.933,1.07,1.32,1.63,1.96,2.23,2.49]
    _ribbon(g, upper, outward, "dark", [(z,.156) for z in zpath], .042, .010)
    _ribbon(g, upper, outward, "metal", [(z,.166) for z in zpath], .010, .014)
    for z in (.90, 2.47):
        x,y,zz = upper(z,.155,.018)
        g.box("carbon",(x,y,zz),(.029,.053,.066),.008)
    cy = 1.096
    grip = [(-.456,cy-.024),(-.445,cy+.031),(-.404,cy+.045),(-.263,cy+.039),(-.248,cy-.015),(-.296,cy-.032)]
    _patch(g, lower, outward, grip, [(1,.002,"paint"),(.91,.006,"dark"),(.79,.009,"carbon")])
    g.beam("metal", lower(-.416,cy+.012,.018), lower(-.292,cy+.012,.018), .012)
    g.box("dark", (1.006,.288,.078), (.147,.061,1.37), .023)
    for x in (.994,1.036,1.058):
        g.box("metal", (x,.321,.078), (.013,.007,1.268), .002)


def _tail(g):
    aft = (0, 0, 1)
    def back(x, y, gap):
        return _rear(g, x, y, gap)
    for side in (-1, 1):
        def leaf(x, y, gap):
            return back(side*x, y, gap)
        # Split doors have a flush return, broad window blanks and exposed hinge knuckles.
        door = [(.009,.599),(.707,.599),(.770,.632),(.806,.733),(.829,1.77),
                (.812,2.231),(.773,2.349),(.693,2.418),(.044,2.431),(.009,2.394)]
        _patch(g, leaf, aft, door, [(1,.005,"dark"),(.989,.014,"dark"),(.966,.027,"paint"),
                                    (.920,.030,"paint"),(.84,.018,"paint")])
        blank = [(.104,1.516),(.628,1.516),(.702,1.570),(.718,2.148),
                 (.669,2.248),(.598,2.276),(.130,2.278),(.089,2.238),(.086,1.565)]
        _patch(g, leaf, aft, blank, [(1,.030,"paint"),(.966,.044,"paint"),(.90,.033,"paint"),(.80,.029,"paint")])
        for y in (.806,2.035):
            hinge = [(.712,y-.045),(.828,y-.053),(.884,y-.040),(.887,y+.043),(.796,y+.049),(.716,y+.028)]
            _patch(g, leaf, aft, hinge, [(1,.031,"dark"),(.92,.044,"metal"),(.77,.048,"carbon")])
            g.cylinder("metal",leaf(.852,y-.065,.061),leaf(.852,y+.065,.061),.022,10)
            for dy in (-.049,.049):
                g.cylinder("dark",leaf(.852,y+dy-.006,.061),leaf(.852,y+dy+.006,.061),.023,10)
            for x in (.745,.799):
                g.cylinder("metal",leaf(x,y,.045),leaf(x,y,.055),.009,8)
        tower = [(.843,1.016),(.883,.989),(.925,1.008),(.930,1.684),(.908,1.738),(.853,1.713),(.838,1.664)]
        _patch(g, leaf, aft, tower, [(1,.010,"dark"),(.963,.026,"dark"),(.837,.040,"#762633")])
        _ribbon(g, leaf, aft, "brake", [(.862,1.081),(.858,1.345),(.862,1.606),(.871,1.676),(.890,1.685)], .016, .047)
        for y,mat in ((1.161,"reverse_lens"),(1.232,"amber"),(1.401,"brake"),(1.471,"brake"),(1.539,"brake")):
            _ribbon(g, leaf, aft, mat, [(.884,y),(.907,y+.007)], .028, .048)
    _parcel(g, back, aft, .373, 1.889, .450, .448, .047)
    g.box("dark", back(.134,1.301,.042), (.158,.118,.020), .015)
    g.box("carbon", back(.137,1.323,.058), (.106,.026,.018), .006)
    third = [(-.171,2.463),(-.156,2.495),(.156,2.495),(.171,2.463),(.151,2.451),(-.151,2.451)]
    _patch(g, back, aft, third, [(1,.005,"dark"),(.91,.019,"dark"),(.76,.022,"brake")])
    for side in (-1,1):
        x = side*.553
        g.box("carbon", (x,.454,back(x,.454,.004)[2]), (.655,.210,.099), .037)
        g.box("brake", (side*.730,.472,back(.730,.472,.068)[2]), (.105,.029,.012), .004)
        g.box("metal", (side*.505,.309,2.791), (.086,.096,.264), .015)
    g.box("rubber", (0,.339,2.838), (1.66,.102,.267), .028)
    for x in (-.71,-.55,-.39,-.23,-.07,.09,.25,.41,.57,.73):
        g.box("carbon", (x,.394,2.855), (.028,.011,.158), .003)


def detail(g):
    _skin(g)
    _nose(g)
    _tail(g)
    for side in (-1, 1):
        _sides(g, side)
