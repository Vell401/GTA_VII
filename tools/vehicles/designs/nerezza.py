"""Nerezza R. A two-seat road car with open brake channels and a top-mounted wing."""
from math import cos, exp, hypot, pi, sin, tau

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, add, clamp, divisions, lerp, mul, oriented_normal, parametric, samples, smooth, sub, unit


SPEC = dict(
    id="nerezza", name="Nerezza R", category="supercar",
    length=4.78, width=2.06, height=1.213, radius=.350, tire=.300,
    axles=(-1.415, 1.370), track=1.707, rim=(7, .764, "split"),
    paint="#574f65", accent="#ada0d1", trim="#686071", caliper="#a695c8",
    clearance=.145, arch_radius=.391, rim_color="#92909b",
    windshield_end=-.379, rear_glass_start=.506, side_glass_end=.743, pillars=(.273,),
    seats=(.005,), doors=(-.927, .347), rear_plate_y=.556, plate_text="NRZ410",
    body=[
        (-2.353, .886, .616, .507), (-2.212, .925, .655, .535),
        (-2.055, .956, .702, .570), (-1.880, .976, .754, .604),
        (-1.644, .997, .818, .650), (-1.415, 1.004, .853, .689),
        (-1.177, .992, .823, .708), (-.943, .965, .775, .710),
        (-.591, .945, .754, .671), (-.143, .937, .747, .642),
        (.222, .943, .767, .654), (.513, .968, .827, .688),
        (.792, 1.005, .905, .724), (1.071, 1.024, .944, .746),
        (1.370, 1.030, .955, .762), (1.686, 1.020, .910, .784),
        (1.975, .986, .850, .788), (2.305, .908, .791, .759),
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
    # The side of the nose turns in below the lamp. The same skin rolls out
    # again above it, enclosing the brake channel continuously into the wheel arch.
    brake_channel = (1 - smooth(-2.255, -1.823, z)) * exp(-((t - .457) / .287) ** 2)
    shoulder = .637 - .085 * exp(-((z + .409) / .58) ** 2) + .155 * smooth(-.12, .91, z)
    door = exp(-((z + .068) / .935) ** 4)
    crown = .022 * exp(-((t - shoulder) / .163) ** 2)
    draw = .043 * exp(-((t - shoulder + .224) / .238) ** 2)
    intake = .073 * exp(-((z - .649) / .395) ** 2 - ((t - .475) / .311) ** 2)
    return -.263 * brake_channel + door * (crown - draw) - intake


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


def _front_corner(g, side):
    forward = (0, 0, -1)
    front = end_surface(g, -1, side)

    def face(x, v, gap):
        y = g.deck_point(g.front, side * x)[1] + v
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

    # The insert follows the curved inner wall all the way to the front of the channel.
    lining = Profile([(g.front, .248, .647), (-2.232, .250, .621),
                      (-2.101, .292, .576), (-2.001, .367, .535), (-1.949, .437, .483)])
    zs = divisions(lining.z, .047)
    across = samples(0, 1, .10)
    def duct(z, t, gap=.006):
        y = lerp(g.sill, g.body(z)[1], lerp(*lining(z), t))
        return g.side_point(z, y, side, gap)
    parametric(g, "carbon", zs, across, duct, (side, 0, 0))
    for z, facing in ((g.front, -1), (zs[-1], 1)):
        for a, b in zip(across, across[1:]):
            g.quad("carbon", duct(z, a), duct(z, b), duct(z, b, -.002),
                   duct(z, a, -.002), (0, 0, facing))
    for t, sign in ((0, -1), (1, 1)):
        for a, b in zip(zs, zs[1:]):
            g.quad("carbon", duct(a, t), duct(b, t), duct(b, t, -.002),
                   duct(a, t, -.002), (0, sign, 0))
    marker = [(z, g.body(z)[1] - .060) for z in samples(-2.256, -2.088, .042)]
    stripe(g, "amber", marker, .009, side_surface(g, side), .005, (side, 0, 0))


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

    # A swept oval plan rounds each outer tip back under the brake channel.
    # The upper and lower skins share the vertices of the rolled perimeter.
    angles = samples(0, tau, tau / 48)
    edge = ((0, .020, 1, 0), (.48, .020, 1, 0), (.78, .020, 1, 0), (.979, .020, 1, 0),
            (.994, .017, .76, .64), (1, .010, 0, 1), (.996, .002, -.64, .77),
            (.984, -.005, -1, 0), (.70, -.005, -1, 0), (0, -.005, -1, 0))
    last = None
    for radius, lift, vertical, horizontal in edge:
        row = []
        for a in angles[:-1]:
            u, v = radius * sin(a), radius * cos(a)
            p = (.915 * u, .135 + .023 * u ** 4 + lift, -2.216 + .087 * u * u - .179 * v)
            up = unit((-.092 / .915 * u ** 3, 1, 0))
            out = unit((.174 * u * cos(a) + .179 * sin(a), 0, -.915 * cos(a)))
            row.append((p, unit(add(mul(up, vertical), mul(out, horizontal)))))
        row.append(row[0])
        if last:
            for i in range(len(row) - 1):
                points, normals = zip(last[i], row[i], row[i + 1], last[i + 1])
                g.quad("carbon", *points, add(normals[0], normals[2]), normals)
        last = row


HOOD = Profile([(-2.314, .366), (-2.048, .482), (-1.788, .536),
                (-1.463, .575), (-1.146, .619)])
HOOD_VENT = Profile([(-1.968, .140, .214, .000), (-1.875, .150, .282, .048),
                     (-1.705, .170, .369, .123), (-1.459, .196, .416, .156)])
VENT_SECTION = Profile([
    (0, 0, 0), (.04, .012, .002), (.12, .033, .17), (.22, .058, .82),
    (.32, .112, .972), (.50, .50, 1), (.68, .888, .972), (.78, .942, .82),
    (.88, .967, .17), (.96, .988, .002), (1, 1, 0),
])


def _bonnet(g, side):
    def skin(z, x, gap=0):
        t = clamp(x / HOOD(z)[0])
        ends = smooth(HOOD.z[0], -2.151, z) * (1 - smooth(-1.311, HOOD.z[-1], z))
        crown = .0045 + .018 * ends * sin(pi * t) ** 2
        return g.deck_point(z, side * x, gap + crown)

    start, stop = HOOD_VENT.z[0], HOOD_VENT.z[-1]
    stations = divisions(HOOD.z + HOOD_VENT.z, .063)
    section = divisions(VENT_SECTION.z, .11)
    across = [0, .2, .4, .6, .8, 1]

    def wing(z, t, outer):
        inside, outside, _ = HOOD_VENT(z)
        x = lerp(outside, HOOD(z)[0], t) if outer else t * inside
        return skin(z, x)

    def well(z, t, opened):
        inside, outside, depth = HOOD_VENT(z)
        u, fall = VENT_SECTION(t)
        drop = depth * fall * smooth(start, start + .097, z) if opened else 0
        return skin(z, lerp(inside, outside, u), -drop)

    for a, b in ((HOOD.z[0], start), (start, stop), (stop, HOOD.z[-1])):
        zs = [z for z in stations if a <= z <= b]
        for outer in (False, True):
            parametric(g, "carbon", zs, across, lambda z, t: wing(z, t, outer), (0, 1, 0))
        opened = a == start
        parametric(g, "carbon", zs, section, lambda z, t: well(z, t, opened), (0, 1, 0))
    for a, b in zip(section, section[1:]):
        g.quad("#192029", well(stop, a, False), well(stop, b, False),
               well(stop, b, True), well(stop, a, True), (0, 0, -1))
    for h in (.040, .078, .116):
        g.beam("metal", skin(stop - .005, .210, -h), skin(stop - .005, .404, -h), .0033)

    # A folded hem closes the entire bonnet to the painted deck, including the cowl.
    for a, b in zip(stations, stations[1:]):
        x0, x1 = HOOD(a)[0], HOOD(b)[0]
        g.quad("dark", skin(a, x0), skin(b, x1), skin(b, x1, -.007),
               skin(a, x0, -.007), (side, 0, 0))
    for z, facing in ((HOOD.z[0], -1), (HOOD.z[-1], 1)):
        row = ([wing(z, t, False) for t in across[:-1]] + [well(z, t, False) for t in section[:-1]]
               + [wing(z, t, True) for t in across])
        for a, b in zip(row, row[1:]):
            g.quad("dark", a, b, (b[0], b[1] - .007, b[2]),
                   (a[0], a[1] - .007, a[2]), (0, 0, facing))


PORT_EDGE = Profile([
    (0, .006, 0), (.70, .006, 0), (.858, .007, 0), (.900, .009, .004),
    (.952, .015, .011), (.991, .017, .014), (1.031, .012, .009),
    (1.074, .003, .002), (1.105, -.004, 0),
])
ROCKER = Profile([(0, 0), (.14, .014), (.30, .024), (.48, .026),
                  (.69, .020), (.84, .011), (1, 0)])


def _door(g, side):
    lateral = (side, 0, 0)
    # The lip turns back into the door skin. Its deepest return lies directly
    # ahead of the rear wheel. All rings share the tangent of the rolled edge.
    def port(u, v, extra=0):
        z = .647 + .258 * u
        y = .462 + .138 * u + .018 * u * u + (.137 + .043 * u) * v
        base, aft = PORT_EDGE(hypot(u, v))
        return g.side_point(z, y, side, base + aft * smooth(-.60, .85, u) + extra)

    def vertex(u, v):
        dz = sub(port(u + .0007, v), port(u - .0007, v))
        dy = sub(port(u, v + .0007), port(u, v - .0007))
        return port(u, v), oriented_normal(dz, dy, lateral)

    angles = samples(0, tau, tau / 40)
    rings = sorted([.22, .45, .58, *PORT_EDGE.z])
    previous = None
    for radius in rings:
        row = [vertex(radius * cos(a), radius * sin(a)) for a in angles[:-1]]
        row.append(row[0])
        if previous is not None:
            mat = "#20252d" if radius <= .858 else "carbon"
            g.sheet(mat, [previous, row], lateral)
        previous = row
    for center in (-.32, .02):
        def vane(s, t):
            u = lerp(-.43, .81, s)
            v = center - .15 * s + .051 * t
            lift = -.002 + .013 * sin(pi * s) ** 2 * (1 - t * t)
            return port(u, v, lift)
        parametric(g, "carbon", samples(0, 1, .10), [-1, -.55, 0, .55, 1], vane, lateral)

    front_tip, front_full, rear_full, rear_tip = -.969, -.746, .720, .948
    def rocker(z, t):
        rise = smooth(-.18, .94, z)
        height = .085 + .031 * rise
        tip_height = .09 * height
        front = smooth(front_tip, front_full, z)
        rear = 1 - smooth(rear_full, rear_tip, z)
        extent = front * rear
        y = .150 + .023 * rise + .43 * height + (t - .43) * lerp(tip_height, height, extent)
        # Round the narrow ends in side view and keep the exposed lip clear of the paint.
        tip = tip_height * (front - rear) * (t * (1 - t)) ** .5
        return g.side_point(z + tip, y, side, .004 + extent * ROCKER(t)[0])

    zs = divisions([front_tip, front_full, rear_full, rear_tip], .039)
    parametric(g, "carbon", zs, ROCKER.z, rocker, lateral)
    # Fold all four edges back to the panel, including the small returns beside the arches.
    ends = ROCKER.z[1:-1]
    rim = ([rocker(z, 0) for z in zs] + [rocker(zs[-1], t) for t in ends]
           + [rocker(z, 1) for z in reversed(zs)] + [rocker(zs[0], t) for t in reversed(ends)])
    for a, b in zip(rim, rim[1:] + rim[:1]):
        normal = (0, a[2] - b[2], b[1] - a[1])
        g.quad("carbon", a, b, (b[0] - side * .008, b[1], b[2]),
               (a[0] - side * .008, a[1], a[2]), normal)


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
        (.993, .979, .022, "paint"), (.970, .923, .043, "carbon"),
        (.938, .823, .047, "carbon"), (.894, .699, .012, "dark")],
        "#181d23", max_step=.106)

    def ramp(x, t):
        rise = .103 - .037 * (x / .805) ** 2
        end = face(x, .136 + rise, .079)[2]
        return x, .135 + rise * t ** 2, lerp(g.rear - .390, end, t)
    span = samples(-.805, .805, .077)
    course = samples(0, 1, .10)
    parametric(g, "carbon", span, course, ramp, (0, -1, 0))
    for a, b in zip(span, span[1:]):
        p, q = ramp(a, 1), ramp(b, 1)
        g.quad("carbon", p, q, (q[0], q[1] + .010, q[2] - .005),
               (p[0], p[1] + .010, p[2] - .005), aft)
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
            top = [ramp(side * x, t) for t in course]
            exit_z = top[-1][2]
            blade = [(z, y + .002) for _, y, z in top]
            blade += [(exit_z + .001, top[-1][1] - .009), (exit_z - .009, .164),
                      (exit_z - .019, .149), (exit_z - .040, .143), (exit_z - .219, .125),
                      (top[0][2] + .036, .130)]
            _plate_yz(g, side * x, blade, .016, "carbon", "dark")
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
