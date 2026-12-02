"""Oriole Seven, a warm silver MPV with sliding doors and a three-place rear bench."""

from math import exp

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from fittings import _seat
from geometry import lerp


SLIDER_REAR = 1.284
SPEC = dict(
    id="oriole", name="Oriole Seven", category="van",
    length=5.13, width=1.994, height=1.815, radius=.349, tire=.232,
    axles=(-1.563, 1.552), track=1.711, arch_radius=.393, clearance=.174,
    paint="#c9c4b8", accent="#939087", trim="#a19381", rim_color="#abb0ac",
    rim=(10, .634, "blade"), seats=(-.659, .399, 1.466),
    # The common door fittings handle the front doors. The sliders have their
    # own dogleg shutline, guide and forward-mounted pull.
    doors=(-1.309, -.148), pillars=(-1.309, -.148, SLIDER_REAR),
    pillar_halfwidth=.036, windshield_end=-.883, rear_glass_start=2.172,
    side_glass_end=2.077, front_plate_y=.529, rear_plate_y=.784,
    plate_text="ORL725",
    body=[
        (-2.565, .878, .870, .897), (-2.413, .925, .914, .921),
        (-2.111, .962, .968, .979), (-1.800, .987, 1.013, 1.025),
        (-1.563, .997, 1.041, 1.050), (-1.297, .980, 1.039, 1.055),
        (-.871, .970, 1.016, 1.043), (-.318, .972, .999, 1.034),
        (.230, .976, 1.002, 1.039), (.670, .982, 1.018, 1.056),
        (1.147, .988, 1.052, 1.077), (1.552, .997, 1.087, 1.102),
        (1.922, .991, 1.108, 1.117), (2.275, .967, 1.103, 1.115),
        (2.474, .941, 1.087, 1.106), (2.565, .918, 1.073, 1.093),
    ],
    cabin=[
        (-1.846, 1.011, 1.022, .882, .867), (-1.674, 1.032, 1.172, .889, .864),
        (-1.388, 1.043, 1.421, .892, .848), (-1.106, 1.031, 1.629, .887, .825),
        (-.883, 1.020, 1.737, .890, .818), (-.592, 1.013, 1.786, .894, .820),
        (-.171, 1.003, 1.805, .899, .827), (.406, 1.011, 1.815, .904, .836),
        (1.034, 1.050, 1.812, .912, .845), (1.505, 1.087, 1.805, .918, .851),
        (1.915, 1.110, 1.788, .914, .853), (2.172, 1.108, 1.760, .902, .849),
        (2.242, 1.106, 1.715, .898, .847), (2.309, 1.104, 1.566, .889, .842),
        (2.381, 1.101, 1.373, .875, .837), (2.439, 1.098, 1.190, .855, .832),
        (2.465, 1.096, 1.103, .838, .828),
    ],
)


def flank(z, t):
    door = exp(-((z - .10) / 1.42) ** 4)
    hollow = exp(-((t - .43 - .071 * z) / .16) ** 2)
    ridge = exp(-((t - .70 - .035 * z) / .085) ** 2)
    return door * (-.053 * hollow + .022 * ridge)


def _front(g):
    front = (0, 0, -1)
    face = end_surface(g, -1)
    upper = [(-.437, .065), (-.305, .076), (.305, .076), (.437, .065),
             (.426, .031), (.364, -.043), (.272, -.069), (-.272, -.069),
             (-.364, -.043), (-.426, .031)]
    end_inset(g, -1, 1, 0, .736, upper,
              [(.990, .94, .025, "paint"), (.972, .83, .029, "metal"),
               (.951, .74, .009, "dark")], "#303539")
    for y, w in ((.710, .321), (.751, .378)):
        stripe(g, "metal", [(-w, y + .009), (-.19, y), (0, y - .001),
                            (.19, y), (w, y + .009)], .010, face, .020, front)
    lower = [(-.575, .066), (-.473, .083), (.473, .083), (.575, .066),
             (.563, .029), (.517, -.047), (.450, -.065), (-.450, -.065),
             (-.517, -.047), (-.563, .029)]
    end_inset(g, -1, 1, 0, .348, lower, [(.984, .93, .035, "paint"),
              (.954, .80, .032, "rubber"), (.932, .70, .010, "dark")], "#272d30")
    for y, w in ((.325, .462), (.366, .493)):
        stripe(g, "dark", [(-w, y + .003), (0, y), (w, y + .003)],
               .014, face, .025, front)

    for side in (-1, 1):
        half = end_surface(g, -1, side)
        lens = [(-.195, .039), (-.155, .066), (-.040, .080), (.109, .098),
                (.155, .085), (.173, .046), (.167, -.005), (.125, -.065),
                (.077, -.078), (-.048, -.065), (-.159, -.037), (-.192, -.012)]
        end_inset(g, -1, side, .652, .748, lens,
                  [(.977, .95, .026, "paint"), (.952, .87, .032, "dark"),
                   (.914, .79, .012, "metal")], "#384247")
        # A long pale brow folds down at the inboard edge of each clear housing.
        stripe(g, "lamp", [(.487, .750), (.494, .776), (.533, .792),
                           (.650, .809), (.754, .824), (.785, .817)],
               .016, half, .035, front)
        for x, y, rx, ry in ((.625, .750, .051, .031), (.735, .763, .041, .032)):
            end_inset(g, -1, side, x, y, ellipse(rx, ry, 14),
                      [(.93, .90, .029, "chrome"), (.72, .68, .033, "#98acaf")],
                      "lamp", base_gap=.014)
        stripe(g, "amber", [(.717, .704), (.760, .709), (.781, .730)],
               .012, half, .029, front)
        duct = [(-.070, .075), (.043, .103), (.075, .082), (.079, .044),
                (.053, -.082), (.009, -.102), (-.054, -.072), (-.075, .019)]
        end_inset(g, -1, side, .707, .400, duct, [(.97, .94, .026, "paint"),
                  (.84, .83, .011, "dark")], "#3c4243")
        stripe(g, "metal", [(.660, .404), (.684, .420), (.741, .435)],
               .012, half, .022, front)
        bonnet = [(-2.471, .427), (-2.370, .491), (-2.180, .580),
                  (-2.034, .654), (-1.880, .767)]
        stripe(g, "dark", bonnet, .006, deck_surface(g, side), .004, (0, 1, 0))


def _slider(g, side):
    out = (side, 0, 0)
    skin = side_surface(g, side)
    # The lower door corner clears the rear wheel as the door slides rearward.
    shut = [(-.119, .270), (.547, .270), (1.030, .272), (1.074, .289),
            (1.091, .329), (1.097, .463), (1.115, .538), (1.165, .623),
            (1.232, .696), (1.275, .741), (1.288, .797), (SLIDER_REAR, 1.043)]
    stripe(g, "dark", shut, .0075, skin, .006, out, max_step=.065)
    pull = [(-.076, .911), (-.063, .931), (.046, .930), (.068, .917),
            (.061, .902), (.033, .891), (-.051, .893)]
    patch(g, "#595750", pull, skin, .005, out)
    for z in (-.052, .043):
        g.cylinder("dark", skin(z, .919, .004), skin(z, .923, .026), .011, 8)
    g.beam("metal", skin(-.059, .923, .025), skin(.050, .923, .025), .010)

    # The rail sits under a painted visor. Only its lower runner is exposed.
    stations = [(1.289, 1.021, .004), (1.323, 1.023, .017),
                (1.432, 1.034, .025), (1.635, 1.051, .026),
                (1.896, 1.066, .025), (2.094, 1.068, .023),
                (2.222, 1.066, .018), (2.289, 1.058, .004)]
    section = [(-1, .003), (-.77, .010), (-.40, .007), (.13, .007),
               (.20, .024), (.52, .026), (.85, .016), (1, .003)]
    bands = ("paint", "metal", "dark", "rubber", "paint", "paint", "paint")
    last = None
    for z, y, span in stations:
        row = [skin(z, y + u * span, depth * min(1, span / .018)) for u, depth in section]
        if last:
            for i, mat in enumerate(bands):
                g.quad(mat, last[i], row[i], row[i + 1], last[i + 1], out)
        last = row


def _rear_pillar_lamp(g, side):
    # Each lens turns the physical corner from the backlight onto the D-pillar.
    # The widths on glass and drops on the sail panel are specified in metres.
    stations = [(2.196, .016, .012), (2.211, .059, .039), (2.242, .091, .070),
                (2.270, .099, .107), (2.309, .103, .122), (2.345, .103, .120),
                (2.381, .106, .108), (2.413, .109, .085), (2.439, .109, .045),
                (2.456, .098, .014), (2.463, .081, .005)]
    section = [(-1, .002), (-.91, .011), (-.79, .017), (-.62, .022),
               (-.46, .022), (-.18, .018), (0, .019), (.32, .017),
               (.57, .015), (.75, .014), (.88, .009), (1, .002)]
    bands = ("dark", "#713542", "brake", "#862d3c", "brake", "#85293b",
             "#85293b", "brake", "#7c2938", "#763643", "dark")
    last = None
    for z, width, drop in stations:
        base, _, _, roof_width = g.cabin(z)
        rail = g.cabin_side(z, 1, side)[1]
        row = []
        for u, depth in section:
            if u < 0:
                x, y, zz = g.cabin_top(z, side * (1 + u * width / roof_width))
            else:
                x, y, zz = g.cabin_side(z, 1 - u * min(drop / (rail - base), .96), side)
            row.append((x + side * (.55 + .40 * u) * depth,
                        y + .28 * depth, zz + (.70 - .28 * u) * depth))
        if last:
            for i, mat in enumerate(bands):
                g.quad(mat, last[i], row[i], row[i + 1], last[i + 1], (side * .7, .3, 1))
        last = row


def _hatch(g):
    rear = (0, 0, 1)
    face = end_surface(g, 1)
    recess = [(-.252, .100), (-.211, .121), (.211, .121), (.252, .100),
              (.237, -.083), (.189, -.111), (-.189, -.111), (-.237, -.083)]
    end_inset(g, 1, 1, 0, .786, recess, [(.983, .94, .016, "paint"),
              (.918, .83, .004, "#8d8980")], "paint")
    stripe(g, "dark", [(-.109, .889), (-.074, .904), (.076, .904), (.109, .889)],
           .016, face, .023, rear)
    for side in (-1, 1):
        _rear_pillar_lamp(g, side)
        half = end_surface(g, 1, side)
        foot = [(-.153, -.028), (-.147, .003), (-.040, .040), (.003, .064),
                (.019, .089), (.090, .088), (.136, .068), (.147, .031),
                (.136, -.013), (.081, -.051), (.015, -.069), (-.066, -.056)]
        end_inset(g, 1, side, .765, .974, foot, [(.982, .95, .022, "dark"),
                  (.949, .88, .026, "#783541")], "#5e2634")
        stripe(g, "brake", [(.637, .955), (.719, .978), (.769, 1.004),
                            (.805, 1.033), (.852, 1.032), (.878, 1.014)],
               .020, half, .031, rear)
        stripe(g, "amber", [(.785, .937), (.822, .942), (.858, .963)],
               .013, half, .031, rear)
        stripe(g, "reverse_lens", [(.649, .937), (.700, .934)], .012, half, .031, rear)
        shut = [(.726, 1.072), (.722, 1.036), (.734, .903), (.747, .763),
                (.746, .614), (.720, .551), (.660, .515), (.482, .506), (0, .506)]
        stripe(g, "dark", shut, .007, half, .005, rear, max_step=.077)
        reflector = [(-.080, -.009), (-.061, .015), (.062, .021), (.083, .009),
                     (.073, -.011), (.039, -.019), (-.065, -.018)]
        end_inset(g, 1, side, .731, .368, reflector,
                  [(.94, .83, .014, "rubber")], "#9e3841")
    # The raised wear pad sits directly under the hatch opening.
    last = None
    for u in (-1, -.92, -.73, -.43, 0, .43, .73, .92, 1):
        rise = .032 * u ** 4
        depth = 1 - .77 * u ** 4
        row = [face(u * .722, y + rise, gap * depth) for y, gap in
               ((.503, .003), (.489, .032), (.470, .046), (.453, .018), (.444, .003))]
        if last:
            for i, mat in enumerate(("dark", "rubber", "dark", "paint")):
                g.quad(mat, last[i], row[i], row[i + 1], last[i + 1], (0, .3, 1))
        last = row

    def glass(u, t):
        x, y, z = g.cabin_top(lerp(g.tailglass, g.backlight, t), u)
        return x, y + .003, z + .021

    g.cylinder("dark", glass(.435, .139), glass(.099, .197), .011, 8)
    for a, b in zip((.315, .126, -.062, -.246), (.126, -.062, -.246, -.414)):
        g.beam("rubber", glass(a, .185 - .032 * a), glass(b, .185 - .032 * b), .008)
    for a, b in zip((-.26, -.13, 0, .13), (-.13, 0, .13, .26)):
        g.quad("brake", glass(a, .903), glass(b, .903),
               glass(b, .953), glass(a, .953), (0, .45, 1))


def _passenger_cabin(g):
    middle, rear = SPEC["seats"][1:]
    # The two outboard portions of the third row come from the standard seat
    # tooling. A fifth passenger behind the front row gets a full folding centre
    # backrest, cushion and head restraint on the common bench base.
    _seat(g, SPEC, 0, rear + .018, .211, False)
    base = g.cabin_side(rear, 0)[1] - .389
    g.box("leather", (0, base, rear + .019), (1.420, .106, .377), bevel=.026)
    for side in (-1, 1):
        g.box("dark", (side * .229, base + .117, rear + .074), (.040, .064, .037),
              bevel=.006)
        g.box("#ae5349", (side * .229, base + .150, rear + .074), (.023, .006, .021))
        arm_y = g.cabin_side(middle, 0)[1] - .110
        g.cylinder("dark", (side * .210, arm_y, middle + .123),
                   (side * .149, arm_y, middle + .123), .034, 10)
        g.box("leather", (side * .166, arm_y + .010, middle + .012),
              (.067, .055, .290), bevel=.022)
    g.loft("#5a5852", [(1.735, .693, .602, .638), (1.832, .799, .601, .644),
                        (2.249, .800, .598, .645), (2.426, .713, .598, .643)])


def detail(g):
    _front(g)
    for side in (-1, 1):
        _slider(g, side)
    _hatch(g)
    _passenger_cabin(g)
