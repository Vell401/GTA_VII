"""Linara Liftback, a four-door aero body with twin tapered backlights."""

from math import exp, pi, sin

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import divisions, parametric, smooth


SPEC = dict(
    id="linara", name="Linara Liftback", category="sedan",
    length=4.82, width=1.86, height=1.478, radius=.334, tire=.215,
    axles=(-1.475, 1.445), track=1.602, clearance=.158, arch_radius=.378,
    paint="#cdd09d", accent="#93987c", trim="#b4a78b", caliper="#797d72",
    rim=(7, .708, "turbine"), rim_color="#c0c3b0",
    seats=(-.320, .704), seat_style="touring",
    # The leading and trailing door edges curve around the wheel openings.
    # Their flush paddles and pressings are built together in _doors.
    doors=(), pillars=(.143, 1.218), pillar_halfwidth=.031,
    windshield_end=-.388, rear_glass_start=1.039, side_glass_end=1.395,
    front_plate_y=.462, rear_plate_y=.533, plate_text="LNR623",
    body=[
        (-2.410, .797, .675, .665), (-2.335, .820, .699, .684),
        (-2.120, .877, .772, .732), (-1.820, .911, .833, .796),
        (-1.475, .926, .874, .858), (-1.268, .919, .885, .886),
        (-.850, .904, .891, .907), (-.306, .899, .903, .923),
        (.265, .905, .920, .936), (.818, .917, .943, .952),
        (1.202, .928, .964, .966), (1.445, .930, .977, .974),
        (1.735, .917, .971, .971), (1.951, .890, .946, .950),
        (2.158, .851, .891, .902), (2.292, .815, .850, .878),
        (2.410, .782, .826, .859),
    ],
    cabin=[
        (-1.492, .854, .863, .778, .771), (-1.330, .868, .955, .792, .763),
        (-1.116, .880, 1.083, .802, .742), (-.842, .889, 1.235, .812, .714),
        (-.583, .891, 1.351, .817, .696), (-.388, .898, 1.413, .820, .686),
        (-.097, .906, 1.464, .823, .682), (.195, .916, 1.478, .824, .685),
        (.491, .926, 1.465, .823, .685), (.807, .939, 1.428, .818, .678),
        (1.039, .950, 1.382, .812, .669), (1.336, .965, 1.304, .804, .662),
        (1.604, .972, 1.214, .784, .662), (1.840, .959, 1.114, .754, .665),
        (2.031, .923, 1.002, .717, .675), (2.141, .896, .908, .694, .686),
    ],
)


def flank(z, t):
    shoulder = .59 + .062 * z + .047 * exp(-((z - 1.15) / .56) ** 2)
    hollow = exp(-((t - shoulder + .110) / .167) ** 2)
    fold = exp(-((t - shoulder - .087) / .106) ** 2)
    return exp(-((z + .02) / 1.49) ** 4) * (.022 * fold - .054 * hollow)


# Developed sections of the headlamp. Negative distances lie on the fascia.
# The same bezel turns onto the bonnet at zero and tapers toward the windscreen.
EYE = [
    (-.168, .538, .555), (-.157, .492, .602), (-.132, .457, .659),
    (-.097, .445, .699), (-.063, .454, .720), (-.028, .478, .733),
    (0, .503, .741), (.044, .542, .750), (.103, .593, .761),
    (.179, .654, .772), (.248, .709, .778), (.301, .752, .779),
    (.328, .775, .780),
]


def _headlamp(g, side):
    def skin(x, s, gap):
        x *= side
        if s < 0:
            top = g.deck_point(g.front, x)[1]
            px, y, z = g.end_point(-1, x, top + s, gap)
            return px, y + gap * max(0, 1 + s / .046), z
        px, y, z = g.deck_point(g.front + s, x, gap)
        return px, y, z - gap * max(0, 1 - s / .058)

    section = ((0, .003), (.031, .014), (.065, .019), (.103, .011),
               (.50, .014), (.898, .011), (.936, .019), (.969, .014), (1, .003))
    finishes = ("rubber", "metal", "#4d655f", "#3a5251", "#3a5251",
                "#4d655f", "metal", "rubber")
    old = None
    for s, left, right in EYE:
        row = [skin(left + t * (right - left), s, gap) for t, gap in section]
        if old:
            for i, material in enumerate(finishes):
                g.quad(material, old[i], old[i + 1], row[i + 1], row[i], (0, 1, -1))
        old = row

    guide = [(.495, -.138), (.468, -.112), (.469, -.088), (.485, -.056),
             (.529, 0), (.563, .044), (.609, .103), (.671, .179), (.739, .263)]
    stripe(g, "lamp", guide, .016, skin, .023, (0, 1, -1), max_step=.050)
    stripe(g, "amber", [(.706, -.057), (.716, -.030), (.726, 0), (.734, .030)],
           .012, skin, .023, (0, 1, -1), max_step=.030)
    x = .560
    y = g.deck_point(g.front, x)[1] - .090
    end_inset(g, -1, side, x, y, ellipse(.051, .041, 20),
              [(.95, .94, .025, "dark"), (.82, .81, .033, "chrome"),
               (.66, .64, .027, "#779793")], "lamp", base_gap=.014)


def _nose(g):
    face = end_surface(g, -1)
    half = [(0, .074), (.291, .072), (.498, .058), (.590, .036),
            (.609, .012), (.592, -.015), (.504, -.044), (.299, -.061), (0, -.063)]
    outline = half + [(-x, y) for x, y in half[-2:0:-1]]
    end_inset(g, -1, 1, 0, .302, outline,
              [(.992, .95, .018, "paint"), (.970, .81, .027, "rubber"),
               (.944, .69, .008, "dark")], "#26332f")
    for y, width in ((.291, .482), (.318, .539)):
        louver = [(-width, y + .002), (-.292, y), (0, y - .005),
                  (.292, y), (width, y + .002)]
        stripe(g, "#617068", louver, .010, face, .018, (0, 0, -1))
    for side in (-1, 1):
        _headlamp(g, side)
        joint = [(-2.365, 0), (-2.359, .268), (-2.327, .387),
                 (-2.217, .493), (-2.050, .584), (-1.827, .658), (-1.497, .756)]
        stripe(g, "dark", joint, .006, deck_surface(g, side), .005, (0, 1, 0))


def _doors(g, side):
    surface, outward = side_surface(g, side), (side, 0, 0)
    paths = [
        [(-1.246, g.body(-1.246)[1]), (-1.209, .706), (-1.143, .575),
         (-1.084, .417), (-1.043, .274), (-.997, .239), (-.858, .227), (.121, .229)],
        [(.143, g.body(.143)[1]), (.149, .714), (.150, .439), (.121, .229)],
        [(.121, .229), (.828, .237), (.980, .262), (1.033, .354),
         (1.074, .484), (1.139, .592), (1.211, .677), (1.306, .746),
         (1.369, .785), (1.392, .865), (1.386, g.body(1.386)[1])],
    ]
    for path in paths:
        stripe(g, "dark", path, .0065, surface, .005, outward, max_step=.068)

    paddle = [(-.088, .003), (-.077, .013), (-.046, .019), (.066, .018),
              (.084, .011), (.088, -.002), (.077, -.014), (.049, -.018),
              (-.066, -.015), (-.083, -.010)]
    for z, y in ((-.019, .809), (1.193, .858)):
        for material, sz, sy, gap in (("dark", 1, 1, .005), ("paint", .922, .747, .007)):
            patch(g, material, [(z + sz * u, y + sy * v) for u, v in paddle],
                  surface, gap, outward)
        stripe(g, "accent", [(z + .045, y - .011), (z + .067, y - .009)],
               .005, surface, .009, outward)

    sill = [(-1.035, .186), (-.931, .206), (-.316, .207), (.396, .213),
            (.890, .224), (.982, .230), (.874, .204), (.388, .191),
            (-.377, .180), (-.924, .178)]
    patch(g, "accent", sill, surface, .006, outward, max_step=.17)
    if side < 0:
        fuel_door = [(1.674, .819), (1.687, .864), (1.715, .878), (1.835, .871),
                     (1.850, .856), (1.845, .791), (1.821, .776), (1.704, .780)]
        stripe(g, "dark", fuel_door, .005, surface, .004, outward, closed=True)


def _split_backlight(g):
    start, end = g.backlight, g.tailglass
    zs = divisions([z for z in g.cabin.z if start <= z <= end] +
                   [start + .030, end - .030], .095)

    def spine(z, t):
        f = smooth(start, end, z)
        half = .034 + .026 * f
        crown = .005 + .012 * (1 - t * t) * sin(pi * (z - start) / (end - start))
        return g.cabin_top(z, t * half / g.cabin(z)[3], crown)

    for material, ts in (("rubber", [-1, -.83]), ("paint", [-.83, 0, .83]),
                         ("rubber", [.83, 1])):
        parametric(g, material, zs, ts, spine, (0, 1, .42))

    for side in (-1, 1):
        def sail(z, v):
            inner = .935 - .237 * smooth(start, end, z)
            u = inner + (.015 * v if v < 0 else (1 - inner) * v)
            rise = .005 + .011 * sin(pi * max(0, v)) - .002 * max(0, v)
            return g.cabin_top(z, side * u, rise)

        parametric(g, "rubber", zs, [-1, 0], sail, (0, 1, .4))
        parametric(g, "paint", zs, [0, .32, .67, 1], sail, (0, 1, .4))

    def header(x, z, gap):
        return g.cabin_top(z, x / g.cabin(z)[3], gap)

    bar = [(-.187, start - .006), (-.138, start - .012), (0, start - .013),
           (.138, start - .012), (.187, start - .006)]
    stripe(g, "dark", bar, .032, header, .005, (0, 1, .3))
    stripe(g, "brake", bar, .013, header, .008, (0, 1, .3))

    g.loft("leather", [(1.068, .622, .823, .850), (1.164, .702, .827, .858),
                       (1.658, .703, .828, .858), (1.959, .625, .822, .844),
                       (2.034, .583, .819, .838)])


def _tail(g):
    # The turned upper edge of the hatch forms the aerodynamic cutoff.
    across = [-1, -.88, -.66, -.38, 0, .38, .66, .88, 1]

    def lip(u, t):
        rear = g.rear - .022 - .117 * u * u
        depth = .117 - .068 * u * u
        rise = .003 + .025 * (1 - u ** 4) * t * t
        return g.deck_point(rear - depth * (1 - t), .702 * u, rise)

    parametric(g, "paint", across, [0, .40, .72, 1], lip, (0, 1, 0))
    for a, b in zip(across, across[1:]):
        pa, pb = lip(a, 1), lip(b, 1)
        za, zb = (g.rear - .022 - .117 * u * u for u in (a, b))
        g.quad("paint", pa, pb, g.deck_point(zb, .702 * b), g.deck_point(za, .702 * a),
               (0, 0, 1))

    lens = [(-.244, -.026), (-.215, -.002), (-.065, .012), (.095, .035),
            (.190, .059), (.226, .056), (.245, .039), (.242, .014),
            (.211, -.006), (.081, -.023), (-.096, -.038), (-.219, -.038)]
    for side in (-1, 1):
        face, aft = end_surface(g, 1, side), (0, 0, 1)
        end_inset(g, 1, side, .498, .731, lens,
                  [(.987, .93, .014, "rubber"), (.960, .80, .022, "#7b3b40"),
                   (.921, .66, .012, "#842e38")], "#662c38", max_step=.087)
        signature = [(.289, .706), (.424, .716), (.580, .734),
                     (.668, .751), (.709, .765), (.720, .764)]
        stripe(g, "brake", signature, .018, face, .026, aft, max_step=.059)
        stripe(g, "amber", [(.636, .731), (.674, .739), (.710, .751)],
               .009, face, .025, aft)
        seam = [(.746, .817), (.753, .792), (.753, .744), (.742, .669),
                (.717, .551), (.673, .478), (.617, .446), (.503, .430), (0, .426)]
        stripe(g, "dark", seam, .006, face, .005, aft, max_step=.074)
        stripe(g, "brake", [(.591, .319), (.655, .324), (.709, .338)],
               .014, face, .010, aft)
    release = [(-.105, .011), (-.068, .021), (.074, .021), (.106, .012),
               (.097, -.004), (.061, -.017), (-.068, -.017), (-.098, -.005)]
    end_inset(g, 1, 1, 0, .662, release,
              [(.968, .91, .015, "paint"), (.865, .68, .005, "dark")], "#3a413a")


def detail(g):
    _nose(g)
    _split_backlight(g)
    _tail(g)
    for side in (-1, 1):
        _doors(g, side)
