"""Juniper LX, a graphite-blue family notchback on 16-inch cast wheels."""

from math import exp, tanh

from coachwork import deck_surface, ellipse, end_inset, end_surface, side_surface, stripe
from geometry import divisions, lerp, smooth


SPEC = dict(
    id="juniper", name="Juniper LX", category="sedan",
    length=4.67, width=1.828, height=1.468, radius=.326, tire=.205,
    axles=(-1.405, 1.360), track=1.565, clearance=.158, arch_radius=.365,
    rim=(6, .634, "classic"), paint="#596976", trim="#83847d",
    seats=(-.303, .644), doors=(-1.010, .168, 1.114), pillars=(.168,),
    pillar_halfwidth=.045, windshield_end=-.511, rear_glass_start=.812,
    side_glass_end=1.172, front_plate_y=.500, rear_plate_y=.688, plate_text="JNL482",
    body=[
        (-2.310, .794, .770, .763), (-2.212, .854, .815, .799),
        (-2.011, .891, .863, .834), (-1.670, .908, .905, .862),
        (-1.405, .913, .918, .894), (-1.154, .905, .902, .922),
        (-.739, .897, .894, .926), (-.083, .889, .905, .929),
        (.546, .895, .930, .946), (1.055, .910, .957, .966),
        (1.360, .914, .973, .976), (1.645, .903, .969, .979),
        (1.891, .886, .964, .980), (2.183, .865, .961, .987),
        (2.267, .849, .950, .973), (2.318, .818, .928, .950),
    ],
    cabin=[
        (-1.171, .908, .920, .816, .807), (-.982, .903, 1.089, .821, .793),
        (-.705, .898, 1.318, .826, .748), (-.511, .901, 1.418, .828, .718),
        (-.292, .906, 1.455, .830, .705), (.142, .916, 1.468, .833, .704),
        (.548, .935, 1.453, .835, .707), (.812, .948, 1.420, .836, .715),
        (.962, .957, 1.365, .837, .722), (1.167, .966, 1.247, .835, .733),
        (1.402, .973, 1.082, .824, .762), (1.625, .973, .981, .803, .796),
    ],
)


def flank(z, t):
    # The long upper fold rises onto the rear door. A lower return starts aft of the front wheel.
    waist = .666 + .075 * tanh(z * 1.65)
    doors = exp(-((z + .06) / 1.62) ** 6)
    return (doors * (.034 * exp(-((t - waist) / .084) ** 2)
                     - .039 * exp(-((t - waist + .165) / .145) ** 2))
            + .024 * exp(-((z - .09) / .90) ** 4 - ((t - .24 - .065 * z) / .10) ** 2))


def _lamps(g, end, side):
    # Distance along the housing passes through zero at the fender corner.
    front = end < 0
    z = g.front if front else g.rear
    outward = (side, 0, end)

    def skin(s, y, gap=0):
        if s < 0:
            edge = g.side_point(z, y)[0]
            x, y, zz = g.end_point(end, side * (edge + s), y)
        else:
            x, y, zz = g.side_point(z - end * s, y, side)
        turn = smooth(-.035, .035, s)
        return x + side * gap * turn, y, zz + end * gap * (1 - turn)

    if front:
        sections = [(-.435, .685, .685), (-.406, .655, .709), (-.300, .642, .733),
                    (-.140, .650, .750), (-.042, .664, .748), (0, .675, .742),
                    (.079, .688, .769), (.193, .732, .791), (.290, .778, .804),
                    (.349, .805, .805)]
        reflector, lens = "#62747b", "#384a54"
    else:
        sections = [(-.532, .849, .849), (-.501, .815, .868), (-.359, .789, .882),
                    (-.210, .796, .900), (-.119, .788, .914), (-.040, .776, .913),
                    (0, .784, .906), (.117, .813, .915), (.265, .863, .922),
                    (.370, .922, .922)]
        reflector, lens = "#9b4650", "#6a2530"

    previous = None
    for s, low, high in sections:
        row = [skin(s, lerp(low, high, t), gap) for t, gap in
               ((0, .003), (.09, .016), (.18, .020), (.25, .011),
                (.75, .011), (.84, .020), (.94, .016), (1, .003))]
        if previous:
            for i, mat in enumerate(("dark", reflector, reflector, lens, reflector, reflector, "dark")):
                g.quad(mat, previous[i], row[i], row[i + 1], previous[i + 1], outward)
        previous = row

    guide = [(s, lerp(lo, hi, .78)) for s, lo, hi in sections[1:-1]]
    if front:
        stripe(g, "lamp", guide[:6], .013, skin, .025, outward, max_step=.045)
        stripe(g, "amber", guide[5:], .012, skin, .025, outward, max_step=.045)
        for x, y, radius in ((.510, .680, .043), (.614, .687, .035)):
            end_inset(g, end, side, x, y, ellipse(radius, .023, 12),
                      [(.84, .84, .028, "chrome"), (.59, .66, .032, "dark")],
                      "lamp", base_gap=.014)
    else:
        stripe(g, "brake", guide, .018, skin, .025, outward, max_step=.045)
        lower = [(s, lerp(lo, hi, .29)) for s, lo, hi in sections[3:-2]]
        stripe(g, "brake", lower, .013, skin, .023, outward, max_step=.045)
        stripe(g, "reverse_lens", [(-.473, .829), (-.402, .821), (-.360, .818)],
               .012, skin, .024, outward)
        stripe(g, "dark", [(-.267, .794), (-.259, .895)], .007, skin, .030, outward)


def _nose(g):
    face = end_surface(g, -1)
    grille = [(-.365, .014), (-.344, .050), (-.312, .061), (-.112, .046),
              (0, .039), (.112, .046), (.312, .061), (.344, .050), (.365, .014),
              (.305, -.032), (.201, -.057), (0, -.063), (-.201, -.057), (-.305, -.032)]
    end_inset(g, -1, 1, 0, .663, grille,
              [(.985, .88, .028, "paint"), (.951, .76, .030, "metal"),
               (.914, .68, .009, "dark")], "#202b30")
    for y, width in ((.644, .241), (.667, .304)):
        stripe(g, "#677377", [(-width, y + .011), (-.11, y), (.11, y), (width, y + .011)],
               .010, face, .021, (0, 0, -1))

    inlet = [(-.541, .043), (-.483, .059), (.483, .059), (.541, .043),
             (.507, -.023), (.451, -.046), (.313, -.059), (-.313, -.059),
             (-.451, -.046), (-.507, -.023)]
    end_inset(g, -1, 1, 0, .339, inlet,
              [(.982, .94, .031, "paint"), (.946, .78, .036, "dark"),
               (.902, .67, .007, "rubber")], "#1c2528")
    for y, width in ((.326, .445), (.353, .473)):
        stripe(g, "dark", [(-width, y + .006), (0, y), (width, y + .006)],
               .013, face, .020, (0, 0, -1))

    cheek = [(-.068, -.064), (-.089, -.040), (-.061, .041), (-.012, .089),
             (.061, .109), (.081, .087), (.068, -.017), (.031, -.065)]
    for side in (-1, 1):
        end_inset(g, -1, side, .665, .413, cheek,
                  [(.95, .96, .031, "paint"), (.81, .80, .045, "paint"),
                   (.71, .66, .010, "dark")], "#39454a")
        stripe(g, "metal", [(.623, .395), (.649, .414), (.705, .426)], .013,
               end_surface(g, -1, side), .027, (0, 0, -1))
        bonnet = [(-2.232, .457), (-2.007, .531), (-1.692, .637), (-1.204, .752)]
        stripe(g, "dark", bonnet, .006, deck_surface(g, side), .004, (0, 1, 0))


def _trunk(g):
    face = end_surface(g, 1)
    pocket = [(-.330, .058), (-.294, .092), (.294, .092), (.330, .058),
              (.281, -.071), (.236, -.097), (-.236, -.097), (-.281, -.071)]
    end_inset(g, 1, 1, 0, .689, pocket,
              [(.978, .93, .022, "paint"), (.915, .83, .006, "#50606a")], "paint")
    stripe(g, "dark", [(-.123, .774), (0, .777), (.123, .774)], .013, face, .025, (0, 0, 1))
    for side in (-1, 1):
        stripe(g, "dark", [(1.638, .680), (1.851, .681), (2.119, .628), (g.rear, .548)],
               .006, deck_surface(g, side), .004, (0, 1, 0))
        half = end_surface(g, 1, side)
        stripe(g, "dark", [(.548, .939), (.545, .897), (.542, .800), (.459, .766),
                           (.370, .614), (.318, .584), (0, .584)],
               .006, half, .004, (0, 0, 1))
        reflector = [(-.084, -.010), (-.068, .013), (.071, .030), (.087, .016),
                     (.066, -.007), (-.052, -.020)]
        end_inset(g, 1, side, .665, .509, reflector,
                  [(.94, .84, .017, "dark"), (.89, .71, .019, "#842e38")], "brake")

    previous = None
    for u in divisions([-1, -.90, -.67, 0, .67, .90, 1], .14):
        f = abs(u)
        roll = 1 - f ** 4
        levels = [(.464 + .021 * f, .003), (.429 + .035 * f, .030 * roll + .003),
                  (.344 + .044 * f, .043 * roll + .003), (.313 + .047 * f, .028 * roll + .003),
                  (.239 + .030 * f, .013 * roll + .003)]
        row = [face(u * (g.side_point(g.rear, y)[0] - .002), y, gap) for y, gap in levels]
        if previous:
            for i, mat in enumerate(("paint", "paint", "paint", "rubber")):
                g.quad(mat, previous[i], row[i], row[i + 1], previous[i + 1], (0, 0, 1))
        previous = row


def detail(g):
    _nose(g)
    _trunk(g)
    for side in (-1, 1):
        _lamps(g, -1, side)
        _lamps(g, 1, side)

    fuel_door = [(1.675, .811), (1.692, .832), (1.832, .834), (1.851, .815),
                 (1.846, .711), (1.828, .696), (1.694, .696), (1.677, .712)]
    stripe(g, "dark", fuel_door, .005, side_surface(g, 1), .004, (1, 0, 0), closed=True)

    # The centre section joins the two outboard rear cushions on the family bench.
    g.loft("leather", [(.430, .124, .598, .645), (.487, .173, .593, .690),
                       (.751, .179, .603, .689), (.854, .166, .614, .665)])
    g.loft("leather", [(.752, .150, .645, .740), (.803, .176, .651, .973),
                       (.867, .172, .664, 1.133), (.912, .155, .684, 1.135)])
    g.loft("leather", [(.984, .656, .886, .915), (1.045, .779, .902, .936),
                       (1.398, .772, .925, .947), (1.614, .736, .937, .952)])
    g.loft("dark", [(1.364, .153, .942, .958), (1.423, .182, .943, 1.001),
                    (1.515, .180, .945, .993), (1.524, .172, .945, .984)])
    g.box("brake", (0, .974, 1.525), (.310, .015, .006), bevel=.002)
