"""Nerezza R. A two-seat road car with open brake channels and a top-mounted wing."""
from math import exp, pi, sin

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, clamp, divisions, lerp, parametric, samples, smooth


SPEC = dict(
    id="nerezza", name="Nerezza R", category="supercar",
    length=4.78, width=2.06, height=1.213, radius=.350, tire=.300,
    axles=(-1.415, 1.370), track=1.707, rim=(7, .764, "split"),
    paint="#574f65", accent="#ada0d1", trim="#686071", caliper="#a695c8",
    clearance=.145, arch_radius=.391, rim_color="#92909b",
    windshield_end=-.379, rear_glass_start=.506, side_glass_end=.743, pillars=(.273,),
    seats=(.005,), doors=(-.927, .347), rear_plate_y=.556, plate_text="NRZ410",
    body=[
        (-2.353, .688, .539, .507), (-2.212, .732, .575, .533),
        (-2.055, .833, .648, .558), (-1.880, .958, .732, .584),
        (-1.644, .990, .798, .621), (-1.415, 1.004, .838, .658),
        (-1.177, .992, .820, .693), (-.943, .965, .775, .710),
        (-.591, .945, .754, .671), (-.143, .937, .747, .642),
        (.222, .943, .767, .654), (.513, .968, .827, .688),
        (.792, 1.005, .905, .724), (1.071, 1.024, .944, .746),
        (1.370, 1.030, .955, .762), (1.686, 1.020, .910, .784),
        (1.975, .986, .850, .788), (2.254, .908, .791, .759),
    ],
    cabin=[
        (-1.045, .747, .754, .738, .736), (-.863, .745, .900, .777, .730),
        (-.595, .737, 1.112, .794, .664), (-.379, .733, 1.199, .797, .621),
        (-.079, .738, 1.213, .800, .612), (.262, .770, 1.206, .798, .605),
        (.506, .811, 1.180, .784, .594), (.714, .842, 1.102, .751, .585),
        (.940, .852, .980, .712, .597), (1.192, .839, .848, .668, .652),
    ],
    deck_open=[(-1.968, -1.459, .438), (1.386, 1.973, .411)],
)


def flank(z, t):
    line = .49 - .16 * exp(-((z + .31) / .45) ** 2) + .21 * smooth(.05, .73, z)
    door = exp(-((z + .12) / .79) ** 4)
    channel = exp(-((z - .680) / .287) ** 2 - ((t - .47) / .29) ** 2)
    return door * (.032 * exp(-((t - line) / .075) ** 2)
                   - .075 * exp(-((t - line + .18) / .20) ** 2)) - .170 * channel


def _plate_yz(g, x, points, thickness, material, edge):
    """Extruded plate in the longitudinal plane; concave profiles retain their openings."""
    def surface(z, y, dx):
        return x + dx, y, z

    h = thickness / 2
    loop = list(zip(points, points[1:] + points[:1]))
    winding = 1 if sum(a[0] * b[1] - b[0] * a[1] for a, b in loop) > 0 else -1
    for side in (-1, 1):
        patch(g, material, points, surface, side * h, (side, 0, 0), max_step=5)
    for a, b in loop:
        normal = (0, winding * (a[0] - b[0]), winding * (b[1] - a[1]))
        g.quad(edge, surface(*a, -h), surface(*b, -h),
               surface(*b, h), surface(*a, h), normal)


# The upper front fenders bridge empty space outside the narrow central crash structure.
# Stations give the root and tip X, height over the hood line, and section depth.
CHEEK = Profile([
    (-2.353, .428, .848, .079, .107), (-2.248, .441, .920, .096, .112),
    (-2.086, .510, .963, .090, .101), (-1.917, .606, .988, .047, .074),
    (-1.767, .715, .973, .022, .040), (-1.627, .821, .940, -.022, .013),
])


def _cheek_point(g, side, z, t, depth=0):
    inner, outer, rise, thickness = CHEEK(z)
    x = lerp(inner, outer, t)
    lift = rise * smooth(-.12, .62, t) + .012 * sin(pi * t)
    return g.deck_point(z, side * x, lift - depth * thickness * (.83 + .17 * t))


def _front_corner(g, side):
    zs = divisions(CHEEK.z, .086)
    across = [0, .15, .31, .49, .67, .84, 1]
    for depth, mat, normal in ((0, "paint", (0, 1, 0)), (1, "carbon", (0, -1, 0))):
        parametric(g, mat, zs, across,
                   lambda z, t: _cheek_point(g, side, z, t, depth), normal)
    for t, normal, mat in ((0, (-side, 0, 0), "dark"), (1, (side, 0, 0), "paint")):
        for a, b in zip(zs, zs[1:]):
            g.quad(mat, _cheek_point(g, side, a, t), _cheek_point(g, side, b, t),
                   _cheek_point(g, side, b, t, 1), _cheek_point(g, side, a, t, 1), normal)
    forward = (0, 0, -1)
    front = end_surface(g, -1, side)
    for a, b in zip(across, across[1:]):
        g.quad("paint", _cheek_point(g, side, g.front, a), _cheek_point(g, side, g.front, b),
               _cheek_point(g, side, g.front, b, 1), _cheek_point(g, side, g.front, a, 1), forward)

    inner, outer, _, _ = CHEEK(g.front)

    def face(x, v, gap):
        y = _cheek_point(g, side, g.front, (x - inner) / (outer - inner))[1] + v
        return front(x, y, gap)

    rim = [(.459, -.068), (.479, -.042), (.560, -.020), (.715, -.013), (.807, -.017),
           (.826, -.029), (.805, -.066), (.747, -.083), (.604, -.078), (.498, -.077)]
    cx, cy = .647, face(.647, -.049, 0)[1]
    outline = [(x - cx, face(x, v, 0)[1] - cy) for x, v in rim]
    end_inset(g, -1, side, cx, cy, outline, [
        (.981, .952, .018, "paint"), (.955, .866, .024, "carbon"),
        (.937, .772, .013, "metal")], "#303141", base_gap=.005, max_step=.065)
    # Two distinct white optical elements. Each includes its own projector and light guide.
    for x, width in ((.502, .124), (.654, .143)):
        blade = [(x, -.054), (x + .026, -.036), (x + width - .013, -.029),
                 (x + width, -.033), (x + width - .011, -.044), (x + .033, -.047),
                 (x + .016, -.059)]
        patch(g, "lamp", blade, face, .027, forward, max_step=.060)
        px = x + .072
        end_inset(g, -1, side, px, face(px, -.061, 0)[1], ellipse(.028, .009, 12),
                  [(.86, .88, .024, "chrome"), (.72, .68, .022, "dark")],
                  "#c4d2da", base_gap=.015)

    # A curved carbon return guides air through the open cheek and out beside the wheel.
    panel = side_surface(g, side)
    lining = [(-2.350, .184), (-2.350, .463), (-2.224, .491), (-2.105, .534),
              (-1.972, .562), (-1.938, .505), (-2.036, .273), (-2.148, .195)]
    patch(g, "carbon", lining, panel, .008, (side, 0, 0), max_step=.080)
    last = None
    for z in samples(-2.257, -2.061, .041):
        edge = _cheek_point(g, side, z, 1)
        row = [(edge[0] + side * .003, edge[1] - h, edge[2]) for h in (.040, .051)]
        if last:
            g.quad("amber", *last, row[1], row[0], (side, 0, 0))
        last = row


def _nose(g):
    face = end_surface(g, -1)
    forward = (0, 0, -1)
    mouth = [(-.615, -.072), (-.581, .002), (-.508, .100), (-.424, .111),
             (-.164, .068), (0, .041), (.164, .068), (.424, .111), (.508, .100),
             (.581, .002), (.615, -.072), (.573, -.104), (.280, -.111),
             (0, -.083), (-.280, -.111), (-.573, -.104)]
    end_inset(g, -1, 1, 0, .318, mouth, [
        (.986, .960, .036, "paint"), (.953, .875, .049, "carbon"),
        (.900, .713, .009, "#323644")], "#161c21", max_step=.103)
    for column in range(-9, 10):
        x = column * .052
        third = min(1.0, abs(x) / .405)
        low, high = .267 - .014 * third, .343 + .041 * third
        stripe(g, "carbon", [(x - .018, low), (x + .018, high)],
               .010, face, .017, forward)

    # Planform of the splitter turns back under the free-standing headlamp fenders.
    last = None
    for u in samples(-1, 1, .10):
        x = u * .953
        bow = abs(u)
        z = -2.397 + .128 * bow ** 2 + .066 * bow ** 6
        y = .126 + .031 * bow ** 4
        rear = -2.077 + .129 * bow ** 2
        row = [(x, y, z + .009), (x, y + .014, z), (x, y + .029, z + .018),
               (x, y + .036 + .041 * bow ** 2, rear - .040), (x, y + .028, rear),
               (x, y + .003, rear - .002)]
        if last:
            for i, normal in enumerate(((0, 0, -1), (0, 1, -1), (0, 1, 0),
                                        (0, 1, 1), (0, 0, 1), (0, -1, 0))):
                j = (i + 1) % len(row)
                g.quad("carbon", last[i], row[i], row[j], last[j], normal)
        if abs(abs(u) - 1) < .001:
            for i in range(1, len(row) - 1):
                g.tri("carbon", row[0], row[i], row[i + 1], (u, 0, 0))
        last = row


HOOD = Profile([(-2.314, .366), (-2.048, .482), (-1.788, .536),
                (-1.463, .575), (-1.146, .619)])
HOOD_VENT = Profile([(-1.968, .140, .214, .012), (-1.875, .150, .282, .064),
                     (-1.705, .170, .369, .123), (-1.459, .196, .416, .156)])


def _bonnet(g, side):
    def skin(z, x, gap=0):
        w = HOOD(z)[0]
        t = x / w
        crown = .009 + .022 * sin(pi * clamp(t)) ** 2
        return g.deck_point(z, side * x, gap + crown)

    start, stop = HOOD_VENT.z[0], HOOD_VENT.z[-1]
    for a, b in ((HOOD.z[0], start), (start, stop), (stop, HOOD.z[-1])):
        zs = divisions([a, b] + [z for z in HOOD.z + HOOD_VENT.z if a < z < b], .092)
        for band in ((0, 1) if a == start else (2,)):
            def top(z, t):
                width = HOOD(z)[0]
                inside, outside, _ = HOOD_VENT(z)
                lo, hi = ((0, inside), (outside, width), (0, width))[band]
                return skin(z, lerp(lo, hi, t))
            parametric(g, "carbon", zs, [0, .23, .5, .76, 1], top, (0, 1, 0))

    last = None
    for z in divisions(HOOD_VENT.z, .075):
        inside, outside, depth = HOOD_VENT(z)
        row = [skin(z, inside), skin(z, inside + .010, -depth),
               skin(z, outside - .010, -depth), skin(z, outside)]
        if last:
            for i, normal in enumerate(((side, 0, 0), (0, 1, 0), (-side, 0, 0))):
                g.quad("dark" if i == 1 else "carbon", last[i], row[i],
                       row[i + 1], last[i + 1], normal)
        else:
            g.quad("carbon", *row, (0, 0, 1))
        last = row
    g.quad("#161c22", *last, (0, 0, -1))
    for h in (.038, .077, .115):
        g.beam("metal", skin(stop - .004, .208, -h), skin(stop - .004, .404, -h), .004)
    for z0, z1 in zip(HOOD.z, HOOD.z[1:]):
        zs = samples(z0, z1, .076)
        for a, b in zip(zs, zs[1:]):
            x0, x1 = HOOD(a)[0], HOOD(b)[0]
            g.quad("dark", skin(a, x0), skin(b, x1), skin(b, x1, -.009),
                   skin(a, x0, -.009), (side, 0, 0))


SHOULDER = Profile([
    (-.963, .598, .018, .003), (-.713, .576, .080, .031),
    (-.299, .552, .089, .039), (.056, .569, .091, .049),
    (.397, .654, .119, .061), (.635, .755, .132, .079),
    (.805, .835, .117, .068), (.989, .887, .071, .032), (1.141, .912, .012, .002),
])


def _door(g, side):
    surface = side_surface(g, side)
    lateral = (side, 0, 0)
    vent = [(.253, .389), (.481, .455), (.661, .558), (.831, .703), (.911, .756),
            (.938, .712), (.899, .535), (.814, .384), (.689, .305), (.454, .288)]
    patch(g, "#1c212a", vent, surface, .020, lateral, max_step=.077)
    stripe(g, "carbon", vent, .025, surface, .032, lateral, max_step=.066, closed=True)
    for a, b in (((.629, .341), (.859, .507)), ((.682, .369), (.880, .568))):
        stripe(g, "carbon", [a, b], .015, surface, .041, lateral, max_step=.057)

    # An upper return runs the length of the door and curls over the rear intake.
    section = [(-1, .04), (-.59, .54), (-.20, .87), (0, 1), (.20, .69), (.42, .05)]
    last = None
    for z in divisions(SHOULDER.z, .086):
        y, width, stand = SHOULDER(z)
        row = [surface(z, y + width * v, stand * d + .003) for v, d in section]
        if last:
            for i in range(len(row) - 1):
                g.quad("paint", last[i], row[i], row[i + 1], last[i + 1], lateral)
        last = row

    last = None
    for z in samples(-.979, .956, .113):
        u = smooth(-.979, .956, z)
        y = .169 + .050 * u ** 4
        row = [surface(z, y - .018, -.009), surface(z, y - .009, .032),
               surface(z, y + .017, .045), surface(z, y + .062 + .052 * u ** 5, .005)]
        if last:
            for i in range(3):
                g.quad("carbon" if i != 1 else "dark", last[i], row[i],
                       row[i + 1], last[i + 1], lateral)
        last = row


def _engine_cover(g):
    deck = deck_surface(g)
    z0, z1, width = SPEC["deck_open"][1]
    frame = [(z0, -width), (z0, width), (z1, width), (z1, -width)]
    stripe(g, "carbon", frame, .031, deck, .010, (0, 1, 0), closed=True)
    g.quad("dark", deck(z0, -width, -.160), deck(z1, -width, -.160),
           deck(z1, width, -.160), deck(z0, width, -.160), (0, 1, 0))
    for end, z in ((1, z0), (-1, z1)):
        g.quad("dark", deck(z, -width), deck(z, width),
               deck(z, width, -.162), deck(z, -width, -.162), (0, 0, end))
    for i in range(8):
        z = z0 + .018 + i * .073
        last = None
        for u in samples(-1, 1, .20):
            x = u * (width + .002)
            bow = .018 * (1 - u * u)
            row = [deck(z + bow, x, -.033), deck(z + bow + .052, x, .014),
                   deck(z + bow + .059, x, .012), deck(z + bow + .056, x, .002),
                   deck(z + bow + .002, x, -.038)]
            if last:
                for j, normal in enumerate(((0, 1, -1), (0, 1, 0), (0, 0, 1),
                                            (0, -1, 0), (0, -1, -1))):
                    k = (j + 1) % len(row)
                    g.quad("carbon", last[j], row[j], row[k], last[k], normal)
            last = row


WING_HALF = .949


def _foil(x, t, upper=True):
    u = min(1.0, abs(x) / WING_HALF)
    lead = 1.818 + .084 * u ** 2
    chord = .392 - .044 * u ** 2
    t = clamp(t)
    swelling = max(0, sin(pi * t)) ** .70
    y = 1.078 + .052 * t + .008 * u * u - .013 * swelling
    y += (.018 * swelling + .002) if upper else (-.032 * swelling - .002)
    return x, y, lead + chord * t


def _wing(g):
    xs = samples(-WING_HALF, WING_HALF, .119)
    ts = [0, .035, .10, .22, .39, .59, .79, .93, 1]
    for upper, facing in ((True, (0, 1, 0)), (False, (0, -1, 0))):
        parametric(g, "carbon", xs, ts, lambda x, t: _foil(x, t, upper), facing)
    for t, toward in ((0, (0, 0, -1)), (1, (0, 0, 1))):
        for a, b in zip(xs, xs[1:]):
            g.quad("carbon", _foil(a, t), _foil(b, t), _foil(b, t, False), _foil(a, t, False), toward)

    for side in (-1, 1):
        x = side * .484
        foot_y = g.deck_point(1.624, x)[1]
        foot = [(1.506, foot_y - .012), (1.550, foot_y + .019), (1.680, foot_y + .019),
                (1.724, foot_y + .003), (1.723, foot_y - .013)]
        _plate_yz(g, x, foot, .080, "dark", "carbon")
        # The upright curves ahead of the leading edge. Only the rear shoe rests on the top skin.
        joint = _foil(x, .51)
        support = [(1.544, foot_y + .010), (1.644, .973), (1.739, 1.116), (1.782, 1.169),
                   (1.831, 1.193), (1.894, 1.197), (1.945, 1.183), (2.010, 1.145),
                   (joint[2] + .029, joint[1] + .001), (joint[2] - .018, joint[1] - .002),
                   (1.961, 1.119), (1.897, 1.149), (1.854, 1.149), (1.823, 1.135),
                   (1.787, 1.089), (1.701, .936), (1.680, foot_y + .009)]
        _plate_yz(g, x, support, .033, "carbon", "dark")
        for z, y in ((1.623, foot_y + .047), (joint[2] - .003, joint[1] + .020)):
            g.cylinder("metal", (x + side * .015, y, z), (x + side * .020, y, z), .009, 8)
        tip = [(1.889, 1.055), (1.889, 1.109), (1.944, 1.137), (2.159, 1.167),
               (2.258, 1.183), (2.241, 1.099), (2.210, 1.070), (2.024, 1.040)]
        _plate_yz(g, side * WING_HALF, tip, .018, "paint", "carbon")
        for a, b in zip(ts, ts[1:]):
            x = side * WING_HALF
            g.quad("carbon", _foil(x, a), _foil(x, b), _foil(x, b, False),
                   _foil(x, a, False), (side, 0, 0))
        def tip_face(z, y, gap):
            return side * (WING_HALF + .009 + gap), y, z
        stripe(g, "accent", [(1.925, 1.098), (1.963, 1.116), (2.112, 1.138),
                             (2.194, 1.151)], .009, tip_face, .001, (side, 0, 0))


def _tail(g):
    aft = (0, 0, 1)
    face = end_surface(g, 1)
    throat = [(-.816, -.036), (-.764, .073), (-.692, .130), (-.446, .123),
              (-.306, .079), (0, .095), (.306, .079), (.446, .123), (.692, .130),
              (.764, .073), (.816, -.036), (.747, -.113), (.548, -.140),
              (0, -.150), (-.548, -.140), (-.747, -.113)]
    end_inset(g, 1, 1, 0, .323, throat, [
        (.985, .968, .057, "paint"), (.947, .897, .117, "carbon"),
        (.885, .691, .014, "dark")], "#181d23", max_step=.106)
    for side in (-1, 1):
        rear = end_surface(g, 1, side)
        lamp = [(-.265, -.020), (-.237, .007), (-.125, .034), (.075, .047),
                (.216, .047), (.272, .020), (.267, -.015), (.204, -.035),
                (.059, -.031), (-.035, -.010), (-.181, -.032), (-.246, -.033)]
        end_inset(g, 1, side, .557, .666, lamp, [
            (.982, .95, .021, "paint"), (.951, .84, .028, "carbon"),
            (.926, .73, .013, "#703346")], "#522732", max_step=.067)
        stripe(g, "brake", [(.332, .652), (.435, .678), (.615, .694), (.746, .695),
                            (.800, .689)], .020, rear, .031, aft)
        stripe(g, "brake", [(.584, .672), (.638, .655), (.747, .654), (.797, .666)],
               .014, rear, .030, aft)
        stripe(g, "reverse_lens", [(.337, .644), (.411, .656)], .009, rear, .030, aft)
        exhaust = [(-.089, -.010), (-.073, .034), (-.033, .045), (.073, .036),
                   (.094, .013), (.080, -.022), (.049, -.041), (-.059, -.034)]
        end_inset(g, 1, side, .600, .508, exhaust, [
            (.99, .98, .040, "carbon"), (.90, .85, .049, "metal"),
            (.82, .67, .014, "dark")], "#15191d", max_step=.060)
        for x in (.192, .431, .670):
            exit_z = rear(x, .244, .140)[2]
            height = .370 + .029 * x
            blade = [(1.858, .147), (2.112, .151), (exit_z - .117, .195),
                     (exit_z - .107, height - .053), (exit_z - .043, height),
                     (exit_z, height - .004), (exit_z - .011, .192),
                     (exit_z - .041, .154), (2.122, .122), (1.875, .133)]
            _plate_yz(g, side * x, blade, .020, "carbon", "dark")
    stop = [(-.125, .718), (-.109, .735), (.109, .735), (.125, .718),
            (.110, .710), (-.110, .710)]
    patch(g, "carbon", stop, face, .007, aft)
    stripe(g, "brake", [(-.103, .723), (0, .726), (.103, .723)], .010, face, .014, aft)


def detail(g):
    _nose(g)
    for side in (-1, 1):
        _front_corner(g, side)
        _bonnet(g, side)
        _door(g, side)
    _engine_cover(g)
    _tail(g)
    _wing(g)
