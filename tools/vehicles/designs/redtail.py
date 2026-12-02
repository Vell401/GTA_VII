"""Redtail 440, a russet big-block fastback with a divided ram-air bonnet."""

from math import cos, exp, pi, sin

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, divisions, parametric


SPEC = dict(
    id="redtail", name="Redtail 440", category="classic",
    length=5.11, width=1.956, height=1.369, radius=.349, tire=.227,
    axles=(-1.475, 1.466), track=1.592, clearance=.203, arch_radius=.393,
    paint="#a74d31", accent="#dabe90", trim="#a16f4c", caliper="dark",
    rim=(5, .572, "classic"), rim_color="metal",
    seats=(.194, 1.004), seat_style="touring", doors=(-.540, .677),
    pillars=(.677,), pillar_halfwidth=.012, windshield_end=.055,
    rear_glass_start=.695, side_glass_end=1.203,
    front_plate_y=.329, rear_plate_y=.702, plate_text="RT440",
    deck_open=[(-1.800, -1.279, .228)],
    body=[
        (-2.482, .882, .800, .812), (-2.322, .911, .833, .827),
        (-2.037, .942, .878, .850), (-1.691, .961, .909, .872),
        (-1.475, .965, .917, .882), (-1.202, .951, .897, .889),
        (-.897, .923, .861, .896), (-.535, .891, .831, .900),
        (-.089, .876, .814, .890), (.322, .879, .817, .877),
        (.600, .895, .844, .880), (.866, .932, .907, .908),
        (1.145, .962, .959, .937), (1.466, .974, .982, .949),
        (1.740, .968, .970, .944), (2.033, .943, .942, .925),
        (2.276, .911, .913, .898), (2.482, .875, .875, .872),
    ],
    cabin=[
        (-.542, .843, .900, .786, .772), (-.466, .841, .981, .791, .756),
        (-.298, .837, 1.124, .795, .724), (-.112, .833, 1.260, .799, .691),
        (.055, .833, 1.336, .800, .673), (.189, .834, 1.361, .800, .668),
        (.357, .836, 1.369, .799, .667), (.538, .846, 1.366, .797, .668),
        (.695, .863, 1.350, .798, .672), (.938, .920, 1.286, .806, .679),
        (1.202, .957, 1.205, .817, .693), (1.480, .973, 1.115, .819, .713),
        (1.716, .964, 1.036, .799, .729), (1.930, .944, .950, .769, .753),
    ],
)


def flank(z, t):
    door_draw = exp(-((z - .006) / 1.006) ** 4 - ((t - .466) / .172) ** 2)
    hip_fold = exp(-((z - 1.146) / .688) ** 2 - ((t - .694) / .107) ** 2)
    return -.049 * door_draw + .022 * hip_fold


def _scoop(g):
    # The mouth looks into a divided duct that drops through the hole in the bonnet.
    contour = Profile([(0, 1), (.47, .980), (.70, .912), (.85, .782),
                       (.951, .500), (1, 0)])
    shape = Profile([(-1.904, .308, .095), (-1.852, .331, .108),
                     (-1.688, .353, .122), (-1.477, .364, .119),
                     (-1.235, .355, .093), (-1.016, .332, .060),
                     (-.809, .290, .029), (-.678, .239, .009), (-.627, .178, -.003)])
    us = [-1, -.978, -.951, -.907, -.85, -.70, -.47, 0, .47, .70, .85, .907, .951, .978, 1]

    def skin(z, u):
        w, h = shape(z)
        return g.deck_point(z, w * u, .0005 + h * contour(abs(u))[0])

    parametric(g, "paint", divisions(shape.z, .097), us, skin, (0, 1, 0))
    section = [(u, contour(abs(u))[0]) for u in us] + [(.60, 0), (0, 0), (-.60, 0)]
    stations = [(-1.904, .308, .0005, .095), (-1.881, .287, .011, .069),
                (-1.804, .256, .010, .064), (-1.712, .217, -.037, .071),
                (-1.576, .197, -.117, .067)]
    rings = [[g.deck_point(z, w * u, base + h * v) for u, v in section]
             for z, w, base, h in stations]
    for k, (near, far) in enumerate(zip(rings, rings[1:])):
        for i, (u, v) in enumerate(section):
            j = (i + 1) % len(section)
            wall = (-u - section[j][0], .56 - v - section[j][1], -.20)
            g.quad("paint" if k == 0 else "dark", near[i], near[j], far[j], far[i],
                   (0, 0, -1) if k == 0 else wall)
    throat = rings[-1]
    for a, b in zip(throat, throat[1:] + throat[:1]):
        g.tri("rubber", g.deck_point(-1.576, 0, -.085), a, b, (0, .2, -1))

    web = []
    for z, _, base, h in stations[1:4]:
        web.append([g.deck_point(z, x, base + gap)
                    for x, gap in ((-.008, 0), (.008, 0), (.008, h), (-.008, h))])
    g.quad("metal", *web[0], (0, 0, -1))
    for a, b in zip(web, web[1:]):
        for i, normal in ((1, (1, 0, 0)), (3, (-1, 0, 0))):
            j = (i + 1) % 4
            g.quad("dark", a[i], a[j], b[j], b[i], normal)


def _bumper(g, end):
    # The stamped blade follows the end face, turns its actual corner and dies
    # into the wing. Each row has an undercut, a polished face and a rolled top.
    end_z = g.front if end < 0 else g.rear
    level = .463 if end < 0 else .498
    section = [(-.044, .001), (-.043, .031), (-.034, .065), (-.013, .073),
               (.021, .068), (.040, .054), (.046, .032), (.043, .001)]
    bands = ("dark", "chrome", "chrome", "chrome", "chrome", "chrome", "metal")

    for side in (-1, 1):
        rows = []
        for f in (0, .24, .45, .68, .84, .94, 1):
            row = []
            for dy, depth in section:
                y = level + .032 * f ** 2 + dy
                x = g.side_point(end_z, y, side)[0] * f
                row.append(g.end_point(end, x, y, depth))
            rows.append((row, 0))
        for turn in (.25, .50, .75, 1):
            angle = turn * pi / 2
            row = []
            for dy, depth in section:
                x, y, z = g.side_point(end_z, level + .032 + dy, side)
                row.append((x + side * depth * sin(angle), y, z + end * depth * cos(angle)))
            rows.append((row, turn))
        for travel, thickness, reach in ((.074, 1, .84), (.161, .87, .59),
                                         (.244, .62, .34), (.306, .30, .11), (.330, .09, .018)):
            row = [g.side_point(end_z - end * travel, level + .032 + dy * thickness,
                                side, depth * reach) for dy, depth in section]
            rows.append((row, 1))
        for (a, t0), (b, t1) in zip(rows, rows[1:]):
            angle = (t0 + t1) * pi / 4
            for i, material in enumerate(bands):
                normal_y = (-.9, -.7, -.2, 0, .4, .8, 1)[i]
                g.quad(material, a[i], b[i], b[i + 1], a[i + 1],
                       (side * sin(angle), normal_y, end * cos(angle)))


def _nose(g):
    face = end_surface(g, -1)
    front = (0, 0, -1)
    grille = [(-.487, .066), (-.444, .099), (-.167, .096), (0, .082), (.167, .096),
              (.444, .099), (.487, .066), (.464, -.059), (.421, -.081), (0, -.107),
              (-.421, -.081), (-.464, -.059)]
    end_inset(g, -1, 1, 0, .659, grille, [(.990, .970, .022, "paint"),
              (.970, .897, .029, "chrome"), (.944, .794, .007, "dark")], "#232626")
    for x in (-.386, -.274, -.161, -.055, .055, .161, .274, .386):
        stripe(g, "#4c504e", [(x, .590 + .013 * abs(x)), (x, .728)], .009, face, .013, front)
    for y in (.607, .642, .676, .710):
        for side in (-1, 1):
            rail = [(0, y - .014), (side * .142, y - .002), (side * .327, y + .001),
                    (side * .442, y + .006)]
            stripe(g, "metal", rail, .008, face, .022, front)

    for side in (-1, 1):
        bezel = [(-.182, -.055), (-.162, -.094), (.134, -.095), (.173, -.066),
                 (.179, .045), (.152, .091), (-.128, .106), (-.172, .075)]
        end_inset(g, -1, side, .671, .665, bezel, [(.987, .968, .022, "paint"),
                  (.956, .896, .025, "metal"), (.936, .822, .009, "dark")], "#30302e")
        for x, y, r in ((.586, .669, .077), (.752, .667, .079)):
            end_inset(g, -1, side, x, y, ellipse(r, r, 20), [(.970, .970, .031, "chrome"),
                      (.887, .887, .034, "chrome"), (.843, .843, .026, "rubber"),
                      (.681, .681, .037, "lamp"), (.328, .328, .043, "lamp")],
                      "lamp", base_gap=.010)
            for dx in (-.024, 0, .024):
                flute = [(x + dx, y - .043, .035), (x + dx, y, .045), (x + dx, y + .043, .035)]
                for a, b in zip(flute, flute[1:]):
                    g.beam("#c8caba", g.end_point(-1, side * a[0], a[1], a[2]),
                           g.end_point(-1, side * b[0], b[1], b[2]), .0028)
        park = [(-.082, -.019), (.067, -.025), (.085, -.011), (.084, .014),
                (.065, .027), (-.071, .024), (-.086, .011)]
        end_inset(g, -1, side, .653, .346, park,
                  [(.95, .89, .017, "chrome"), (.86, .71, .021, "amber")], "amber")


def _tail(g, side):
    bezel = [(-.253, -.073), (-.230, -.109), (.184, -.095), (.242, -.073),
             (.259, .008), (.248, .077), (.207, .102), (-.202, .101), (-.251, .077)]
    end_inset(g, 1, side, .569, .720, bezel, [(.986, .955, .022, "chrome"),
              (.956, .891, .025, "metal"), (.925, .817, .008, "dark")], "#352e2b")
    # Each fluted red casting steps up at its lower outboard corner. The dark
    # lamp bucket remains visible through the three notches.
    notch = [(-.064, -.043), (-.048, -.070), (.013, -.070), (.013, -.042),
             (.045, -.042), (.062, -.019), (.069, .045), (.053, .067),
             (-.040, .071), (-.059, .054)]
    half_face = end_surface(g, 1, side)
    for x, y in ((.416, .718), (.568, .720), (.718, .722)):
        end_inset(g, 1, side, x, y, notch, [(.973, .967, .023, "metal"),
                  (.901, .895, .028, "dark"), (.819, .818, .041, "brake"),
                  (.689, .715, .044, "brake")], "brake", base_gap=.009)
        for yy in (-.014, .009, .032):
            stripe(g, "#8c3433", [(x - .032, y + yy), (x + .036, y + yy - .003)],
                   .004, half_face, .046, (0, 0, 1))
    end_inset(g, 1, side, .541, .367, ellipse(.051, .027, 16),
              [(.95, .91, .016, "chrome"), (.84, .76, .020, "reverse_lens")], "reverse_lens")
    end_inset(g, 1, side, .689, .286, ellipse(.071, .043, 20),
              [(.96, .91, .038, "metal"), (.84, .72, .041, "chrome"),
               (.79, .64, .004, "dark")], "#222321")


def detail(g):
    _scoop(g)
    _nose(g)
    for end in (-1, 1):
        _bumper(g, end)
    for side in (-1, 1):
        _tail(g, side)
        bonnet = [(-2.409, 0), (-2.406, .374), (-2.379, .597), (-2.307, .660),
                  (-1.992, .696), (-1.492, .707), (-1.032, .723), (-.610, .758)]
        stripe(g, "dark", bonnet, .006, deck_surface(g, side), .0045, (0, 1, 0))
        # A painted coachline follows the waist down the door and back up the quarter.
        stations = divisions([g.front + .14, *g.body.z[1:-1], g.rear - .14], .130)
        line = [(z, g.body(z)[1] - .069) for z in stations]
        stripe(g, "accent", line, .012, side_surface(g, side), .0058, (side, 0, 0))
        rocker = [(-1.046, .309), (-.941, .289), (-.626, .277), (.483, .274),
                  (.872, .284), (1.036, .307)]
        stripe(g, "chrome", rocker, .024, side_surface(g, side), .007, (side, 0, 0))

    # A hinged fuel cap sits on the driver's rear quarter below the coachline.
    flank_skin = side_surface(g, -1)
    for r, depth, material in ((.074, .005, "dark"), (.068, .010, "chrome"),
                               (.058, .015, "metal")):
        cap = [(1.916 + u, .775 + v) for u, v in ellipse(r, r, 20)]
        patch(g, material, cap, flank_skin, depth, (-1, 0, 0))
    g.beam("chrome", flank_skin(1.881, .777, .021), flank_skin(1.949, .777, .021), .008)
