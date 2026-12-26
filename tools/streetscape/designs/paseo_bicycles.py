"""Paseo. A step-through cruiser and a city bike locked either side of a vacant hoop."""

from math import cos, pi, radians, sin, tau
from types import SimpleNamespace

from architecture.geometry import Model, cross, normalized, subtract


TITLE = "Велопарковка Paseo с велосипедами"
CATEGORY = "Дорога и парковка"

YAW = 25.0
C, S = cos(radians(YAW)), sin(radians(YAW))
PITCH, STAGGER = 1.12, .148
RAIL, LEG, CROWN, LOCK = .157, .335, .754, .483
VACANT = -.197  # Offset for a 0.92 m clear approach beside the cruiser.
# Bay (+1) faces the sidewalk, (-1) faces away. Both chains are on the rider's right.
CRUISER = SimpleNamespace(bay=1, wheelbase=1.136, radius=.343, seat=.902)
CITY = SimpleNamespace(bay=-1, wheelbase=1.060, radius=.352, seat=.960)


def _rotate(bay, v):
    x, y, z = v
    sign = -1 if bay < 0 else 1
    return sign*(x*C + z*S), y, sign*(z*C - x*S)


def _world(bay, point):
    x, y, z = _rotate(bay, point)
    return x + bay*PITCH, y, z - bay*STAGGER


class _Bay(Model):
    """Draw in bicycle coordinates. Batch the three bays into the same GLB surfaces."""

    def __init__(self, model, bay):
        self.model = model
        self.bay = bay

    def _face(self, mat, points, uvs=None, normals=None):
        if normals:
            normals = [_rotate(self.bay, n) for n in normals]
        self.model._face(mat, [_world(self.bay, p) for p in points], uvs, normals)


def _palette(m):
    return SimpleNamespace(
        coral=m.mat("Paseo guava lacquer", "#ed6043", .30, .19),
        aqua=m.mat("Paseo lagoon lacquer", "#18aaa7", .32, .25),
        blue=m.mat("Paseo navy powder coat", "#294860", .42, .24),
        steel=m.mat("Paseo satin aluminium", "#c5cfce", .33, .71),
        iron=m.mat("Paseo blued steel", "#526064", .45, .55),
        rubber=m.mat("Paseo charcoal rubber", "#282d35", .82),
        tan=m.mat("Paseo saddle leather", "#97482c", .54),
        cane=m.mat("Paseo honey reed", "#dda05c", .73),
        cream=m.mat("Paseo warm white trim", "#ffedc5", .51, .07),
        amber=m.mat("Paseo amber reflectors", "#ffad28", .30, .08, .11),
    )


def _sweep(m, sections, sides=8, caps=False):
    """A continuous tube. Each ring specifies its centre, radius and outgoing finish."""
    directions = [normalized(subtract(b[0], a[0])) for a, b in zip(sections, sections[1:])]
    axis = (1, 0, 0) if abs(directions[0][0]) < .9 else (0, 1, 0)
    circle = [(cos(tau*i/sides), sin(tau*i/sides)) for i in range(sides)]
    for k, (p, radius, mat) in enumerate(sections):
        a = directions[max(0, k-1)]
        b = directions[min(k, len(directions)-1)]
        tangent = normalized(tuple(u+v for u, v in zip(a, b)))
        up = normalized(cross(tangent, axis))
        axis = cross(up, tangent)
        normals = [tuple(u*c + v*s for u, v in zip(axis, up)) for c, s in circle]
        ring = [tuple(x + radius*n for x, n in zip(p, normal)) for normal in normals]
        if k:
            for i in range(sides):
                j = (i+1) % sides
                m._face(previous_mat, (previous[i], previous[j], ring[j], ring[i]),
                        normals=(before[i], before[j], normals[j], normals[i]))
        elif caps:
            m._face(mat, ring[::-1])
        previous, before, previous_mat = ring, normals, mat
    if caps:
        m._face(mat, ring)


def _pipe(m, mat, radius, *points, sides=6, caps=False):
    _sweep(m, [(p, radius, mat) for p in points], sides, caps)


def _stand(m, p, x):
    # The feet use a small oval plate and two flush hex bolts. The tube stays
    # continuous over the shoulders, with a replaceable pad in the centre.
    for z in (-LEG, LEG):
        m.prism(p.iron, [(x+.084*cos(i*pi/4), z+.054*sin(i*pi/4)) for i in range(8)], 0, .016)
        for side in (-1, 1):
            m.cyl(p.steel, (x + side*.056, .020, z), .011, .008, 6)
    path = [((x, .016, -LEG), .031, p.iron), ((x, .033, -LEG), .024, p.blue),
            ((x, .548, -LEG), .024, p.cream), ((x, .588, -LEG), .024, p.blue)]
    for side in (-1, 1):
        for k in range(4):
            t = pi/6 * (k if side < 0 else 3-k)
            path.append(((x, CROWN-.115+.115*sin(t), side*(LEG-.115+.115*cos(t))), .024, p.blue))
        if side < 0:
            path.extend([((x, CROWN, z), r, mat) for z, r, mat in (
                (-.155, .024, p.rubber), (-.148, .031, p.rubber),
                (.148, .031, p.rubber), (.155, .024, p.blue))])
    path.extend([((x, .588, LEG), .024, p.cream), ((x, .548, LEG), .024, p.blue),
                 ((x, .033, LEG), .024, p.iron), ((x, .016, LEG), .031, p.iron)])
    _sweep(m, path)
    _pipe(m, p.steel, .016, (x, LOCK, -LEG), (x, LOCK, LEG))


def _turn(m, y, z, profile, steps):
    """Revolve an axial section about X. A single section joins each rim to its tyre."""
    unit = [(cos(i*tau/steps), sin(i*tau/steps)) for i in range(steps)]
    rings = [[(x, y+r*c, z+r*s) for c, s in unit] for x, r, _ in profile]
    for k, ((x0, r0, mat), (x1, r1, _)) in enumerate(zip(profile, profile[1:])):
        a, b = rings[k:k+2]
        ns = [normalized((r0-r1, (x1-x0)*c, (x1-x0)*s)) for c, s in unit]
        for i in range(steps):
            j = (i+1) % steps
            if not r0:
                m.tri(mat, a[i], b[j], b[i])
            elif not r1:
                m.tri(mat, a[i], a[j], b[i])
            else:
                m._face(mat, (a[i], a[j], b[j], b[i]), normals=(ns[i], ns[j], ns[j], ns[i]))


def _wheel(m, p, bike, z):
    y = bike.radius
    classic = bike is CRUISER
    w, rim = (.029, y-.050) if classic else (.019, y-.031)
    inside = rim - (.018 if classic else .027)
    wall = p.cream if classic else p.rubber
    edge = p.steel if classic else p.blue
    _turn(m, y, z, (
        (-.009, inside, edge), (-.014, rim, wall), (-w, y-w, p.rubber),
        (-w*.83, y-w*.34, p.rubber), (0, y, p.rubber), (w*.83, y-w*.34, p.rubber),
        (w, y-w, wall), (.014, rim, edge), (.009, inside, p.steel),
        (-.009, inside, edge)), 32)
    _turn(m, y, z, (
        (-.061, 0, p.iron), (-.061, .012, p.steel), (-.037, .017, p.iron),
        (.037, .017, p.steel), (.061, .012, p.iron), (.061, 0, p.iron)), 8)

    # Distribute the spoke heads across two flanges, with opposing tangential lacing.
    phase = .095 if z > 0 else -.068
    for i in range(20):
        t = i*tau/20 + phase
        u = t + (1.14 if i % 4 < 2 else -1.14)
        side = 1 if i % 2 else -1
        _pipe(m, p.steel, .0024, (side*.034, y+.014*cos(u), z+.014*sin(u)),
              (0, y+(inside+.004)*cos(t), z+(inside+.004)*sin(t)), sides=3)
    t = phase + (5 if z > 0 else 12)*tau/20
    m.beam(p.amber, (0, y+.186*cos(t), z+.186*sin(t)),
           (0, y+.245*cos(t), z+.245*sin(t)), .012, .023)


def _mudguard(m, p, z):
    # A folded lip runs down either side of the crown. Leave 12 mm of tyre clearance.
    y = CRUISER.radius
    front = z < 0
    start, stop = (-54, 105) if front else (-102, 95)
    for i in range(17):
        t = radians(start + (stop-start)*i/16)
        ring = [(x, y+r*cos(t), z+r*sin(t)) for x, r in (
            (0, .355), (-.036, .344), (-.032, .358), (0, .364), (.032, .358), (.036, .344))]
        if i:
            for j in range(len(ring)):
                mat = p.iron if j < 2 else p.coral
                m.quad(mat, previous[j-1], ring[j-1], ring[j], previous[j])
        else:
            m._face(p.coral, ring)
        previous = ring
    m._face(p.coral, [ring[0], *reversed(ring[1:])])
    t = radians(87 if front else 77)
    for side in (-1, 1):
        _pipe(m, p.steel, .004, (side*.047, y, z),
              (side*.032, y+.354*cos(t), z+.354*sin(t)), sides=4)


def _seat_z(y):
    return .097 + .335*(y-.288)


def _saddle(m, p, bike):
    # Broad rolled cantle on the cruiser, a narrower racing saddle on the city bike.
    classic = bike is CRUISER
    mat, width = (p.tan, .102) if classic else (p.rubber, .078)
    y, z = bike.seat, _seat_z(bike.seat-.065)
    for side in (-1, 1):
        _pipe(m, p.iron, .005, (side*.034, y-.035, z+.070),
              (side*.013, y-.064, z), (side*.016, y-.032, z-.091), sides=4)
    for k, (depth, w, rise) in enumerate((
            (-.154, .18, -.012), (-.136, .30, -.006), (-.070, .32, -.009),
            (-.025, .57, -.005), (.026, .97, .003), (.075, 1, .012), (.104, .75, .017))):
        ring = [(x*width*w, y+rise+h, z+depth) for x, h in (
            (-.80, -.042), (.80, -.042), (1, -.029), (.86, -.008),
            (0, 0), (-.86, -.008), (-1, -.029))]
        if k:
            for j in range(len(ring)):
                finish = p.rubber if j == 1 else mat
                m.quad(finish, previous[j-1], previous[j], ring[j], ring[j-1])
        else:
            m._face(mat, ring[::-1])
        previous = ring
    m._face(mat, ring)


def _frame(m, p, bike):
    classic = bike is CRUISER
    paint = p.coral if classic else p.aqua
    half, hub = bike.wheelbase/2, bike.radius
    collar = .751 if classic else .792
    post = p.steel if classic else p.iron
    _sweep(m, [((0, h, _seat_z(h)), r, mat) for h, r, mat in (
        (.288, .020, paint), (collar-.058, .017, p.cream), (collar-.033, .017, paint),
        (collar, .017, post), (collar+.012, .019, post), (collar+.017, .014, post),
        (bike.seat-.051, .014, post))], caps=True)
    _saddle(m, p, bike)

    # The fork blades and rear stays flare around both sidewalls before meeting the frame.
    for side in (-1, 1):
        dropout = (side*.050, hub, half)
        _pipe(m, paint, .011, dropout, (side*.051, .300, .185), (side*.026, .288, .097))
        _pipe(m, paint, .009, dropout, (side*.044, .628, .333),
              (side*.011, collar-.020, _seat_z(collar-.020)))
        _sweep(m, [
            ((side*.050, hub, -half), .010, paint),
            ((side*.051, .416, -.491 if classic else -.480), .012, paint),
            ((side*.049, .690, -.391), .016, post),
            ((side*.037, .724, -.377), .017, post),
            ((0, .736, -.371), .017, post)], sides=7, caps=True)

    # The two shallow arcs leave a clear step above the bottom bracket.
    if classic:
        _pipe(m, paint, .021, (0, .288, .097), (0, .316, -.014), (0, .355, -.092),
              (0, .426, -.171), (0, .554, -.259), (0, .761, -.362), sides=8)
        _pipe(m, paint, .014, (0, .479, _seat_z(.479)), (0, .475, .029),
              (0, .490, -.073), (0, .545, -.163), (0, .688, -.252), (0, .860, -.328))
    else:
        _sweep(m, [((0, .288+.474*t, .097-.459*t), .025-.004*t, mat) for t, mat in (
            (0, paint), (.65, p.blue), (.78, p.cream), (.82, p.blue), (.86, paint), (1, paint))])
        _pipe(m, p.blue, .017, (0, .767, _seat_z(.767)), (0, .832, -.338), sides=8)
    top = .903 if classic else .865
    _sweep(m, [((0, h, -.371+.335*(h-.736)), r, mat) for h, r, mat in (
        (.730, .025, post), (.757, .024, paint), (top-.027, .024, p.cream),
        (top-.015, .024, paint), (top, .024, post), (top+.014, .014, post),
        (1.019 if classic else .921, .014, post))], caps=True)


def _lock(m, p, bike):
    # The upper run rests on the horizontal rail. The return passes through
    # the small gap between the seat tube and the rear wheel just above the axle.
    def point(x, t):
        return bike.bay*x, LOCK-.025+.047*t, .146-.025*t

    loop = [(.045, -1), (-RAIL, -1), (-RAIL-.038, -.71),
            (-RAIL-.054, 0), (-RAIL-.038, .71), (-RAIL, 1), (.045, 1)]
    _pipe(m, p.rubber, .010, *(point(x, t) for x, t in loop))
    _pipe(m, p.amber, .016, point(.045, -1.18), point(.045, 1.18), sides=8, caps=True)
    # Fold-out side stand takes the load, with a rubber foot planted on the pavement.
    _pipe(m, p.iron, .009, (-.039, .312, .264), (-.180, .008, .472))
    m.box(p.rubber, (-.180, .009, .472), (.033, .018, .055))


def _drivetrain(m, p, bike):
    classic = bike is CRUISER
    r, gear = (.091, .043) if classic else (.096, .039)
    y, z = bike.radius, bike.wheelbase/2
    # Both sprockets run in the same chain plane, outboard of the right-hand stay.
    _pipe(m, p.iron, .026, (-.072, .288, .097), (.072, .288, .097), sides=9, caps=True)
    _turn(m, .288, .097, (
        (.062, r-.016, p.steel), (.062, r, p.iron), (.071, r, p.steel),
        (.071, r-.016, p.iron), (.062, r-.016, p.steel)), 16)
    _turn(m, y, z, (
        (.056, 0, p.steel), (.062, gear, p.iron), (.071, gear, p.steel),
        (.071, 0, p.steel)), 10)
    for i in range(5):
        t = i*tau/5
        m.beam(p.steel, (.066, .288, .097),
               (.066, .288+(r-.012)*cos(t), .097+(r-.012)*sin(t)), .008, .016)
    for side in (-1, 1):
        m.beam(p.iron, (.066, .288+side*(r-.004), .097),
               (.066, y+side*(gear-.004), z), .009, .009)
        # Opposed crank arms end in platforms with two inset amber pedal reflectors.
        t = radians(28 if classic else -47)
        height, depth = .288+side*.168*cos(t), .097+side*.168*sin(t)
        m.beam(p.steel, (side*.081, .288, .097), (side*.081, height, depth), .020, .025)
        _pipe(m, p.iron, .014, (side*.078, height, depth), (side*.138, height, depth))
        m.box(p.rubber, (side*.144, height, depth), (.087, .021, .078))
        for end in (-1, 1):
            m.box(p.amber, (side*.144, height, depth+end*.039), (.057, .010, .003))
    if classic:
        # Thin pressed metal covers the upper chain run, leaving the crank visible.
        m.beam(p.coral, (.066, .374, .070), (.066, .385, .563), .021, .031)
        m.beam(p.cream, (.077, .373, .115), (.077, .382, .514), .003, .005)
    else:
        _pipe(m, p.iron, .018, (-.032, y, z), (-.045, y, z), caps=True)
        _turn(m, y, z, (
            (-.032, .058, p.steel), (-.032, .076, p.iron),
            (-.028, .076, p.steel), (-.028, .058, p.iron), (-.032, .058, p.steel)), 12)
        for i in range(4):
            t = i*pi/2
            m.beam(p.steel, (-.030, y, z), (-.030, y+.061*cos(t), z+.061*sin(t)), .004, .011)
        m.box(p.blue, (-.040, y+.070, z-.036), (.044, .044, .050))


def _handlebars(m, p, bike):
    classic = bike is CRUISER
    y, z, metal = (1.020, -.350, p.steel) if classic else (.946, -.417, p.iron)
    stem = (0, 1.019, -.276) if classic else (0, .921, -.309)
    _pipe(m, metal, .019, stem, (0, y, z), sides=8, caps=True)
    _pipe(m, metal, .022, (-.026, y, z), (.026, y, z), sides=8, caps=True)
    for side in (-1, 1):
        if classic:
            path = [(0, y, z), (side*.091, y, z), (side*.139, 1.036, -.357),
                    (side*.200, 1.102, -.328), (side*.233, 1.115, -.278)]
            grip = (side*.308, 1.123, -.169)
        else:
            path = [(0, y, z), (side*.120, y, z), (side*.216, .960, -.401)]
            grip = (side*.333, .963, -.380)
        _pipe(m, metal, .012, *path)
        start = path[-1]
        _sweep(m, [(tuple(a+t*(b-a) for a, b in zip(start, grip)), radius, mat)
                   for t, radius, mat in (
                       (0, .020, p.iron), (.14, .020, p.tan if classic else p.rubber),
                       (.89, .017, metal), (1, .019, metal))], caps=True)
        # Brake levers, ferrules and continuous runs from handlebar to the fork or rear stays.
        lever = (start[0], start[1]-.018, start[2]-.047)
        tip = (grip[0]-.028*side, grip[1]-.027, grip[2]-.061)
        _pipe(m, p.steel, .006, start, lever, tip, caps=True)
        housing = [lever, (side*.144, y-.044, z-.061), (side*.063, y-.089, z-.065)]
        if side > 0:
            housing += [(.032, .803, -.379), (.046, .711, -.397)]
        else:
            housing += [(-.042, .846, -.355), (-.028, .824, -.320)]
            if not classic:
                housing += [(-.025, .764, .255), (-.051, .660, .344),
                            (-.050, .422, .494)]
        _pipe(m, p.rubber, .0032, *housing, sides=4)
    if classic:
        m.cyl(p.tan, (.111, 1.046, -.353), .019, .025, 8)
        m.cyl(p.steel, (.111, 1.064, -.353), .027, .020, 10, .016)
    else:
        # A small headlamp hangs below the stem, clear of the brake housing.
        m.box(p.blue, (0, .905, -.421), (.072, .055, .074))
        m.box(p.cream, (0, .905, -.459), (.059, .039, .006))


def _basket(m, p):
    # Tapered open basket over the front wheel. Separate uprights and courses
    # retain daylight through the sides even without an alpha texture.
    z = -.579

    def rim(y, inset=0):
        x, d = .148+.220*(y-.787)-inset, .105+.151*(y-.787)-inset
        return [(u, z+v) for u, v in (
            (x-.028, -d), (x, -d+.028), (x, d-.028), (x-.028, d),
            (-x+.028, d), (-x, d-.028), (-x, -d+.028), (-x+.028, -d))]

    m.prism(p.tan, rim(.796), .781, .794)
    for side in (-1, 1):
        _pipe(m, p.steel, .006, (side*.054, .343, -.568), (side*.093, .785, -.632))
        _pipe(m, p.iron, .008, (side*.084, .785, -.579),
              (side*.084, .785, -.455), (side*.016, .835, -.335))
        for i in range(-4, 5):
            m.beam(p.cane, (i*.030, .789, z+side*.103), (i*.040, .988, z+side*.133), .016, .008)
        for i in range(-3, 4):
            m.beam(p.cane, (side*.146, .789, z+i*.025), (side*.190, .988, z+i*.035), .014, .008)
    for y, h, finish in ((.790, .022, p.cane), (.841, .016, p.cane),
                          (.885, .016, p.cane), (.929, .016, p.cane), (.976, .022, p.tan)):
        bands = [[(x, level, v) for x, v in rim(level, inset)] for level, inset in (
            (y, -.006), (y+h, -.006), (y+h, .009), (y, .009))]
        for j in range(4):
            a, b = bands[j-1], bands[j]
            for i in range(8):
                m.quad(finish, a[i-1], b[i-1], b[i], a[i])
    m.box(p.tan, (0, .900, -.710), (.090, .054, .012))
    for x in (-.032, .032):
        _pipe(m, p.steel, .005, (x, .900, -.712), (x, .900, -.719), caps=True)
    m.profile(p.cream, [(-.019, .901), (0, .889), (.019, .901), (0, .911)], -.718, -.715)


def _carrier(m, p):
    # Rails over the rear tyre carry a single roll-top pannier on the non-drive side.
    for side in (-1, 1):
        x = side*.079
        _pipe(m, p.iron, .008, (side*.012, .770, .254), (x, .747, .376),
              (x, .747, .754), (x, .732, .778), (x, .711, .778), caps=True)
        _pipe(m, p.iron, .006, (x, .747, .443), (side*.050, .352, .530), (x, .747, .726))
    for z in (.411, .572, .707):
        _pipe(m, p.iron, .006, (-.079, .747, z), (.079, .747, z))
    m.box(p.blue, (0, .718, .777), (.167, .039, .019))
    m.box(p.coral, (0, .719, .790), (.110, .026, .013))
    outline = [(-.212, .458), (-.198, .434), (-.105, .434), (-.080, .472),
               (-.080, .745), (-.108, .761), (-.219, .761), (-.232, .705)]
    m.profile(p.blue, outline, .427, .715)
    m.box(p.aqua, (-.165, .757, .571), (.144, .049, .301))
    m.box(p.aqua, (-.231, .700, .571), (.019, .083, .301))
    for z in (.486, .656):
        m.box(p.rubber, (-.240, .706, z), (.009, .154, .019))
        m.box(p.iron, (-.244, .662, z), (.012, .030, .032))
        m.box(p.rubber, (-.151, .782, z), (.181, .007, .019))
    m.box(p.cream, (-.221, .539, .570), (.011, .026, .184))
    m.box(p.amber, (-.148, .539, .716), (.069, .026, .006))


def _colliders():
    boxes = []
    for bay in (0, 1, -1):
        def part(center, size):
            boxes.append((_world(bay, center), size, YAW))

        x = -bay*RAIL if bay else VACANT
        for z in (-LEG, LEG):
            part((x, .012, z), (.168, .024, .108))
            part((x, .354, z), (.048, .676, .048))
        part((x, CROWN, 0), (.062, .062, .603))
        part((x, LOCK, 0), (.034, .034, 2*LEG))
        if not bay:
            continue
        bike = CRUISER if bay > 0 else CITY
        r = bike.radius
        for z in (-bike.wheelbase/2, bike.wheelbase/2):
            part((0, r, z), (.082, r*1.52, r*2))
            part((0, r, z), (.104, r*2, r*1.10))
        part((0, .544, -.057), (.143, .680, .765))
        part((-.075*bay, LOCK-.025, .146), (.297, .131, .104))
        part((0, bike.seat-.062, _seat_z(bike.seat-.065)-.025), (.183, .133, .258))
        part((0, .285, .097), (.365, .315, .298))
        part((-.126, .114, .405), (.139, .228, .193))
        if bay > 0:
            part((0, 1.074, -.268), (.640, .139, .243))
            part((0, .889, -.579), (.393, .216, .276))
        else:
            part((0, .947, -.395), (.677, .075, .136))
            part((-.161, .609, .571), (.177, .352, .312))
            part((0, .728, .579), (.170, .064, .445))
    return boxes


COLLIDERS = _colliders()


def build(m):
    p = _palette(m)
    _stand(_Bay(m, 0), p, VACANT)
    for bike in (CRUISER, CITY):
        bay = _Bay(m, bike.bay)
        _stand(bay, p, -bike.bay*RAIL)
        for z in (-bike.wheelbase/2, bike.wheelbase/2):
            _wheel(bay, p, bike, z)
            if bike is CRUISER:
                _mudguard(bay, p, z)
        _frame(bay, p, bike)
        _drivetrain(bay, p, bike)
        _handlebars(bay, p, bike)
        _lock(bay, p, bike)
        if bike is CRUISER:
            _basket(bay, p)
        else:
            _carrier(bay, p)
