"""Arcflash E9, a two-seat battery-electric hypercar with bridged cooling tunnels."""
from math import exp, pi, sin

from coachwork import (deck_surface, distant_flanks, distant_side_surface, end_inset,
                       end_surface, patch, side_surface, stripe)
from geometry import Profile, divisions, oriented_normal, parametric, samples, sub


SPEC = dict(
    id="arcflash", name="Arcflash E9", category="supercar",
    length=4.82, width=2.06, height=1.155, radius=.354, tire=.316,
    axles=(-1.475, 1.450), clearance=.142, arch_radius=.391,
    paint="#c4ec43", accent="#475c68", trim="#50666a",
    rim=(10, .807, "steel"), rim_color="#6c818a",
    seats=(.015,), doors=(-.984, .676), pillars=(),
    windshield_end=-.402, rear_glass_start=.473, side_glass_end=.695,
    rear_plate_y=.435, plate_text="ARC009",
    body=[
        (-2.410, .741, .469, .406), (-2.297, .822, .521, .458),
        (-2.116, .935, .628, .535), (-1.855, .994, .782, .626),
        (-1.494, 1.015, .853, .727), (-1.210, .997, .809, .730),
        (-.845, .964, .741, .722), (-.410, .941, .718, .718),
        (.105, .935, .738, .726), (.554, .959, .778, .729),
        (.994, 1.003, .830, .752), (1.448, 1.030, .878, .782),
        (1.759, 1.020, .857, .782), (2.070, .987, .803, .759),
        (2.272, .940, .759, .739), (2.410, .855, .720, .713),
    ],
    cabin=[
        (-1.224, .751, .759, .704, .700), (-1.078, .742, .827, .734, .682),
        (-.778, .728, .992, .773, .633), (-.520, .718, 1.105, .786, .573),
        (-.402, .718, 1.133, .788, .553), (-.074, .729, 1.154, .786, .532),
        (.178, .745, 1.151, .777, .522), (.473, .766, 1.115, .753, .509),
        (.766, .782, 1.054, .711, .493), (1.063, .798, .968, .630, .459),
        (1.314, .799, .873, .531, .425), (1.498, .797, .804, .397, .391),
    ],
)


def flank(z, t):
    """Pull the door skin inboard of the freestanding aerofoil."""
    if not -1.047 < z < 1.054:
        return 0
    along = (z + 1.047) / 2.101
    hollow = .44 + .16 * along
    return sin(pi * along) ** .9 * (
        -.146 * exp(-((t - hollow) / .32) ** 2)
        + .019 * exp(-((t - hollow - .26) / .11) ** 2))


def _hood_seal(g, side):
    # Stagger the two banks of the narrow seal so they survive the traffic mesh reduction.
    stations = [(-2.256, .388, .007), (-2.160, .418, .008), (-2.018, .447, .009),
                (-1.972, .471, .010), (-1.904, .484, .010), (-1.761, .539, .011),
                (-1.679, .555, .011), (-1.587, .589, .011), (-1.519, .593, .010),
                (-1.447, .612, .010), (-1.369, .612, .009), (-1.275, .627, .008)]
    hood = deck_surface(g, side)
    top, foot, normals = [], [], []
    for z, x, lift in stations:
        top.append(hood(z, x, lift))
        foot.append(hood(z, x, -.008))
        dz = sub(hood(z + .001, x), hood(z - .001, x))
        dx = sub(hood(z, x + .001), hood(z, x - .001))
        normals.append(oriented_normal(dz, dx, (0, 1, 0)))
    for i in range(len(top) - 2):
        g.tri("dark", *top[i:i + 3], (0, 1, 0), normals[i:i + 3])
    last = len(top) - 1
    for start, outward in ((1, side), (2, -side)):
        bank = [0, *range(start, last, 2), last]
        for i, j in zip(bank, bank[1:]):
            g.quad("rubber", top[i], top[j], foot[j], foot[i], (outward, 0, 0))


def _nose(g, side):
    forward, up = (0, 0, -1), (0, 1, 0)
    face, hood = end_surface(g, -1, side), deck_surface(g, side)
    # The low projectors sit below the curved upper running lights.
    housing = [(-.216, -.042), (-.182, -.018), (.001, .033), (.124, .057),
               (.197, .052), (.189, -.008), (.138, -.035), (.041, -.038),
               (-.135, -.049), (-.203, -.048)]
    end_inset(g, -1, side, .507, .366, housing,
              [(1, 1, .014, "carbon"), (.967, .91, .021, "accent"),
               (.937, .80, .010, "dark")], "#263c43", max_step=.065)
    for x, y, radius in ((.481, .354, .017), (.561, .367, .023)):
        g.cylinder("metal", face(x, y, .012), face(x, y, .021), radius, 16)
        g.ellipsoid("#91afb4", face(x, y, .023), (radius * .81, radius * .82, .008), 12, 6)
        g.ellipsoid("lamp", face(x, y + .002, .030), (radius * .48, radius * .33, .004), 8, 4)
    stripe(g, "lamp", [(.337, .339), (.409, .359), (.529, .389),
                      (.630, .407), (.677, .406)], .012, face, .023, forward)
    stripe(g, "amber", [(.648, .351), (.666, .354), (.679, .366)],
           .012, face, .018, forward)

    cheek = [(-.220, -.028), (-.157, .025), (.113, .077), (.182, .053),
             (.189, -.018), (.138, -.038), (-.114, -.045)]
    end_inset(g, -1, side, .481, .231, cheek,
              [(1, 1, .022, "accent"), (.91, .72, .008, "carbon")], "dark")
    stripe(g, "accent", [(.371, .218), (.499, .234), (.602, .257), (.640, .269)],
           .013, face, .017, forward)

    blade = [(-2.401, .579), (-2.391, .625), (-2.330, .685), (-2.212, .765),
             (-2.033, .838), (-2.084, .785), (-2.234, .685), (-2.346, .607)]
    patch(g, "accent", blade, hood, .008, up, max_step=.075)
    stripe(g, "lamp", [(-2.393, .612), (-2.322, .675), (-2.209, .746),
                       (-2.096, .801)], .013, hood, .013, up)
    _hood_seal(g, side)


def _splitter(g):
    # Its leading edge follows the nose in plan and folds upward at each tip.
    def point(u, section):
        rise, overhang = section
        x = .723 * u
        y = .149 + .034 * u ** 4 + rise
        return g.end_point(-1, x, y, overhang)

    cross_section = [(.021, -.030), (.014, .014), (.002, .040), (-.012, .036),
                     (-.020, .015), (-.014, -.044)]
    us = samples(-1, 1, .11)
    for a, b, material, normal in zip(cross_section, cross_section[1:],
            ("carbon", "accent", "carbon", "carbon", "dark"),
            ((0, 1, 0), (0, 1, -1), (0, 0, -1), (0, -1, -1), (0, -1, 0))):
        for u, v in zip(us, us[1:]):
            g.quad(material, point(u, a), point(v, a), point(v, b), point(u, b), normal)


def _side_bridge(g, side, distant=False):
    panel = distant_side_surface(g, side) if distant else side_surface(g, side)
    outward = (side, 0, 0)
    recess = [(-.911, .310), (-.780, .407), (-.494, .477), (.052, .552),
              (.550, .659), (.838, .696), (1.002, .646), (.917, .469),
              (.696, .346), (.205, .298), (-.544, .276)]
    if distant:
        patch(g, "carbon", recess, panel, .020, outward, max_step=.36)
    else:
        patch(g, "carbon", recess, panel, .012, outward, max_step=.135)
        for z, low, high in ((.752, .429, .612), (.828, .465, .643), (.898, .511, .647)):
            stripe(g, "accent", [(z - .035, low), (z, high)], .015, panel, .021, outward)

    # Closed aerofoil sections. The two feet enter the skin. Midspan has an
    # open air gap on its inboard face, visible from above and along the flank.
    blade = Profile([
        (-1.028, .307, .028, .014, .036), (-.907, .330, .054, .043, .048),
        (-.663, .349, .049, .116, .060), (-.302, .382, .044, .160, .074),
        (.125, .442, .049, .179, .082), (.506, .527, .059, .157, .082),
        (.767, .608, .069, .096, .066), (.931, .683, .056, .048, .058),
        (1.044, .725, .021, .010, .041),
    ])
    if distant:
        section = [(0, .86), (1, .61), (1, -.64), (0, -.88)]
        finishes = ("#677e88", "accent", "carbon")
        stations = blade.z
    else:
        section = [(.06, .69), (.25, 1), (.78, .81), (.99, .42), (1, -.28),
                   (.79, -.68), (.20, -1), (0, -.54), (.06, .69)]
        finishes = ("accent", "accent", "#677e88", "accent", "accent", "carbon", "carbon", "dark")
        stations = divisions(blade.z, .10)
    for a, b, material in zip(section, section[1:], finishes):
        def surface(z, t):
            y, half_height, gap, depth = blade(z)
            chord = a[0] + (b[0] - a[0]) * t
            lift = a[1] + (b[1] - a[1]) * t
            if distant:
                gap = min(.068, gap * .5)
                depth = gap + .008
            return panel(z, y + half_height * lift, gap - depth * (1 - chord))

        normal = (-side * (b[1] - a[1]), b[0] - a[0], 0)
        parametric(g, material, stations, [0, 1], surface, normal)


def _roof(g):
    up = (0, 1, 0)
    crown = [(-.394, -.909), (-.394, .909), (-.25, .946), (.17, .929),
             (.440, .852), (.468, .735), (.468, -.735), (.440, -.852),
             (.17, -.929), (-.25, -.946)]
    patch(g, "#35464d", crown, g.cabin_top, .006, up, max_step=.16)
    # Each raised rail broadens over the roof and converges down the backlight.
    rail = Profile([
        (-1.211, .948, .013, .003), (-.915, .947, .028, .009),
        (-.554, .942, .037, .014), (-.198, .930, .049, .017),
        (.184, .904, .066, .018), (.459, .867, .074, .019),
        (.807, .791, .083, .020), (1.115, .675, .068, .017),
        (1.335, .565, .049, .011), (1.486, .501, .013, .003),
    ])
    stations = divisions(rail.z, .10)
    for side in (-1, 1):
        def ribbon(z, t):
            center, width, rise = rail(z)
            return g.cabin_top(z, side * (center + t * width), .006 + rise * (1 - t * t))

        parametric(g, "accent", stations, [-1, -.74], ribbon, up)
        parametric(g, "paint", stations, [-.74, -.33, .30, .68, 1], ribbon, up)


def _tail(g):
    back, aft = end_surface(g, 1), (0, 0, 1)

    def level(x):
        return .629 + .039 * (x / .81) ** 2

    # A continuous recessed carrier spans both corners. The lit blade is
    # divided by swept opaque partitions, including a partition on center.
    xs = [-.818, -.791, -.61, -.36, 0, .36, .61, .791, .818]
    top = [(x, level(x) - .64 + (.022 if abs(x) < .81 else .009)) for x in xs]
    bottom = [(x, level(x) - .64 - (.035 if abs(x) < .81 else .017)) for x in reversed(xs)]
    end_inset(g, 1, 1, 0, .64, top + bottom,
              [(1, 1, .018, "accent"), (.986, .87, .026, "carbon"),
               (.978, .83, .013, "dark")], "#492933", max_step=.10)
    for side in (-1, 1):
        face = end_surface(g, 1, side)
        for i in range(8):
            x = .012 + .099 * i
            end = x + .087
            lens = [(x, level(x) - .013), (x + .010, level(x) + .008),
                    (end, level(end) + .008), (end - .010, level(end) - .013)]
            patch(g, "brake", lens, face, .028, aft)
        panel = side_surface(g, side)
        wrap = [(1.982, .697), (2.114, .698), (2.267, .686), (2.403, .669)]
        stripe(g, "carbon", wrap, .040, panel, .008, (side, 0, 0))
        stripe(g, "brake", wrap, .014, panel, .013, (side, 0, 0))

    valance = [(-.785, .353), (-.632, .356), (-.430, .278), (0, .249),
               (.430, .278), (.632, .356), (.785, .353), (.746, .210),
               (.589, .159), (0, .153), (-.589, .159), (-.746, .210)]
    patch(g, "carbon", valance, back, .014, aft)
    for side in (-1, 1):
        for x in (.270, .561):
            tip = g.end_point(1, side * x, .214, .026)[2]
            stations = [(1.973, .121, .144), (2.180, .094, .145),
                        (tip - .035, .105, .163), (tip, .151, .208)]
            for a, b in zip(stations, stations[1:]):
                def edge(row, width, top):
                    z, low, high = row
                    return side * (x + width), high if top else low, z

                for width in (-.009, .009):
                    g.quad("carbon", edge(a, width, 0), edge(a, width, 1),
                           edge(b, width, 1), edge(b, width, 0), (side * width, 0, 0))
                g.quad("accent", edge(a, -.009, 0), edge(b, -.009, 0),
                       edge(b, .009, 0), edge(a, .009, 0), (0, -1, 0))
            g.quad("accent", edge(b, -.009, 0), edge(b, .009, 0),
                   edge(b, .009, 1), edge(b, -.009, 1), aft)


def detail(g, sides=True):
    _splitter(g)
    _roof(g)
    _tail(g)
    for side in (-1, 1):
        _nose(g, side)
        if sides:
            _side_bridge(g, side)
    # Flush charge-port door on the left rear quarter.
    socket = [(1.905, .602), (1.932, .647), (2.051, .660), (2.086, .638),
              (2.077, .558), (2.041, .538), (1.932, .546)]
    panel = side_surface(g, -1)
    stripe(g, "dark", socket, .007, panel, .007, (-1, 0, 0), closed=True)
    stripe(g, "metal", [(1.953, .625), (1.987, .629)], .008, panel, .009, (-1, 0, 0))


def distant(g):
    distant_flanks(g, detail, _side_bridge)
