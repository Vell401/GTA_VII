"""Kestrel RS, a three-door hot hatch with pressed wings and a roof-edge aerofoil."""

from math import cos, exp, pi, sin

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, stripe
from geometry import clamp, divisions, lerp, parametric, samples, smooth


BONNET = (-1.88, -1.055, .628)
SPEC = dict(
    id="kestrel", name="Kestrel RS", category="sport",
    length=4.03, width=1.86, height=1.445, radius=.325, tire=.225,
    axles=(-1.176, 1.287), track=1.556, arch_radius=.365, clearance=.147,
    paint="#d7a12d", accent="#575851", trim="#615b4b", caliper="#a44731",
    rim=(5, .739, "split"), rim_color="#646664", seats=(-.079, .805), seat_style="sport",
    doors=(-.787, .546), pillars=(.546,), pillar_halfwidth=.042,
    windshield_end=-.344, rear_glass_start=1.388, side_glass_end=1.282,
    front_plate_y=.585, rear_plate_y=.666, plate_text="KRS624", deck_open=[BONNET],
    body=[
        (-1.970, .782, .741, .716), (-1.811, .843, .776, .733),
        (-1.582, .884, .842, .767), (-1.236, .906, .889, .816),
        (-1.015, .895, .881, .864), (-.784, .870, .866, .881),
        (-.482, .854, .870, .887), (.106, .849, .886, .905),
        (.505, .860, .919, .923), (.801, .888, .955, .942),
        (1.093, .909, .997, .956), (1.338, .914, 1.014, .966),
        (1.582, .901, 1.001, .972), (1.803, .869, .964, .968),
        (1.960, .813, .909, .942),
    ],
    cabin=[
        (-1.024, .860, .875, .774, .766), (-.860, .876, 1.022, .786, .754),
        (-.582, .882, 1.253, .791, .707), (-.344, .883, 1.382, .790, .666),
        (-.113, .888, 1.432, .787, .651), (.182, .898, 1.445, .786, .653),
        (.545, .918, 1.437, .789, .661), (.824, .948, 1.422, .790, .665),
        (1.096, .984, 1.405, .782, .664), (1.281, 1.007, 1.388, .769, .658),
        (1.388, 1.010, 1.370, .759, .652), (1.522, 1.004, 1.285, .755, .666),
        (1.666, .983, 1.099, .749, .704), (1.762, .968, .980, .736, .728),
    ],
)


def flank(z, t):
    shoulder = exp(-((z + 1.18) / .48) ** 4) + exp(-((z - 1.29) / .54) ** 4)
    hollow = exp(-((z + .02) / .77) ** 4 - ((t - .41 - .10 * z) / .177) ** 2)
    return .027 * shoulder * exp(-((t - .68) / .22) ** 2) - .065 * hollow


def _bonnet(g):
    start, end, half = BONNET

    def stamping(z, u):
        t = clamp((z - start) / (end - start))
        ridge = .44 + .30 * t
        relief = .049 * exp(-((abs(u) - ridge) / .145) ** 2)
        relief -= .012 * exp(-((abs(u) - ridge + .16) / .16) ** 2)
        relief *= sin(pi * t) ** 2 * (1 - u ** 8) ** 2
        return g.deck_point(z, half * u, relief)

    zs = divisions([start, *(z for z in g.body.z if start < z < end), end], .088)
    parametric(g, "paint", zs, samples(-1, 1, .075), stamping, (0, 1, 0))
    for side in (-1, 1):
        shutline = [(-1.899, 0), (-1.893, .302), (-1.853, .514), (-1.741, .601),
                    (-1.490, .654), (-1.255, .682), (-1.055, .722)]
        stripe(g, "dark", shutline, .007, deck_surface(g, side), .005, (0, 1, 0))


def _nose(g):
    front = (0, 0, -1)
    face = end_surface(g, -1)
    grille = [(-.384, .112), (.384, .112), (.459, .092), (.551, -.030),
              (.528, -.086), (.443, -.117), (-.443, -.117), (-.528, -.086),
              (-.551, -.030), (-.459, .092)]
    end_inset(g, -1, 1, 0, .386, grille, [
        (.993, .973, .027, "paint"), (.962, .866, .035, "carbon"),
        (.936, .772, .008, "dark")], "#202629")
    for y, width in ((.316, .427), (.354, .470), (.393, .443), (.432, .405), (.455, .380)):
        stripe(g, "#515754", [(-width, y + .003), (0, y - .005), (width, y + .003)],
               .012, face, .018, front)
    for x in (-.310, -.140, .140, .310):
        stripe(g, "dark", [(x * 1.12, .311), (x, .462)], .013, face, .013, front)

    # The leading edge projects furthest under the radiator and returns into each cheek.
    stations = samples(-.742, .742, .105)
    sections = ((.222, .002), (.210, .024), (.192, .042), (.175, .035), (.168, -.020))
    last = None
    for x in stations:
        edge = (abs(x) / .742) ** 3
        row = [face(x, y + .031 * edge, gap * (1 - .67 * edge)) for y, gap in sections]
        if last:
            for i, normal in enumerate(((0, 1, -1), (0, 1, -1), front, (0, -1, 0))):
                g.quad("carbon", last[i], row[i], row[i + 1], last[i + 1], normal)
        if x in (stations[0], stations[-1]):
            for i in range(1, len(row) - 1):
                g.tri("carbon", row[0], row[i], row[i + 1], (x, 0, 0))
        last = row

    lamp = [(-.183, -.002), (-.131, .028), (.138, .062), (.164, .051),
            (.151, -.003), (.112, -.035), (-.101, -.050), (-.160, -.038)]
    projector = [(-.046, .010), (-.034, .024), (.032, .024), (.048, .012),
                 (.043, -.014), (.027, -.024), (-.031, -.024), (-.046, -.013)]
    duct = [(-.077, .050), (-.034, .089), (.078, .107), (.080, .072),
            (.061, -.086), (-.015, -.088), (-.071, -.028)]
    for side in (-1, 1):
        face = end_surface(g, -1, side)
        end_inset(g, -1, side, .579, .650, lamp, [
            (.985, .933, .017, "paint"), (.955, .841, .027, "metal"),
            (.923, .735, .011, "dark")], "#29363a", max_step=.075)
        end_inset(g, -1, side, .627, .649, projector, [
            (.918, .850, .024, "metal"), (.748, .699, .035, "#96b0b3")],
            "lamp", base_gap=.012)
        stripe(g, "lamp", [(.425, .642), (.456, .662), (.547, .674),
                            (.637, .684), (.704, .689)], .013, face, .030, front)
        stripe(g, "amber", [(.695, .655), (.717, .665)], .017, face, .029, front)
        end_inset(g, -1, side, .664, .387, duct, [
            (.978, .983, .019, "paint"), (.861, .909, .027, "carbon"),
            (.740, .792, .006, "dark")], "#202629")
        for y in (.352, .394):
            stripe(g, "#535955", [(.631, y - .007), (.715, y + .005)], .013, face, .018, front)


def _quarter_and_sill(g, side):
    outward = (side, 0, 0)

    def sail(z, t, gap):
        return g.cabin_side(z, t, side, gap)

    # A rising pressed sail closes the lower corner of the glazed opening.
    # The quarter-light shares its upper and front seals with the roof and B-pillar.
    belt = [(.587, .043), (.715, .098), (.919, .213), (1.100, .377),
            (1.236, .565), (1.345, .766), (1.411, .923)]
    panel = [(.587, 0), (1.492, 0), (1.492, .955), (1.411, .955), *reversed(belt)]
    patch(g, "paint", panel, sail, .006, outward, max_step=.102)
    stripe(g, "dark", belt, .021, sail, .010, outward, max_step=.063)

    states = [(-.792, .286, .013), (-.696, .245, .027), (-.430, .223, .037),
              (.408, .221, .037), (.662, .237, .038), (.825, .280, .027),
              (.905, .323, .008)]
    previous = None
    for z, top, depth in states:
        row = [g.side_point(z, y, side, gap) for y, gap in (
            (top, .004), (top - .021, depth), (.175, depth + .009),
            (.151, depth - .005), (.151, -.020))]
        if previous:
            for i, mat in enumerate(("paint", "paint", "carbon", "dark")):
                g.quad(mat, previous[i], row[i], row[i + 1], previous[i + 1],
                       outward if i < 3 else (0, -1, 0))
        if z in (states[0][0], states[-1][0]):
            for i in range(1, len(row) - 1):
                g.tri("carbon", row[0], row[i], row[i + 1], (0, 0, z))
        previous = row


def _spoiler(g):
    def point(u, chord, rise, gap=0):
        x, y, z = g.cabin_top(1.307 + .045 * u * u, u)
        return x + u * chord * .018, y + rise, lerp(z, 1.673 - .044 * u * u, chord) + gap

    profile = [(0, -.009), (.10, .010), (.34, .026), (.70, .033), (.91, .032),
               (1, .025), (1, -.004), (.80, -.009), (.40, -.008), (.10, -.016)]
    span = samples(-1, 1, .125)
    for a, b in zip(span, span[1:]):
        for i, (t, h) in enumerate(profile):
            v, k = profile[(i + 1) % len(profile)]
            toward = (0, v - t, h - k)
            g.quad("paint" if i <= 5 else "carbon", point(a, t, h), point(b, t, h),
                   point(b, v, k), point(a, v, k), toward)
    for side in (-1, 1):
        for i in range(1, len(profile) - 1):
            g.tri("paint", point(side, *profile[0]), point(side, *profile[i]),
                  point(side, *profile[i + 1]), (side, 0, 0))
        # A molded cheek runs along the painted edge of the backlight.
        upper = [(u * side, t) for u, t in ((.937, .08), (.989, .08), (.989, .81), (.937, .81))]
        crown = [point(u, t, -.008) for u, t in upper]
        foot = [g.cabin_top(lerp(1.352, 1.631, t), u) for u, t in upper]
        for i, normal in enumerate(((0, 0, -1), (side, 0, 0), (0, 0, 1), (-side, 0, 0))):
            j = (i + 1) % len(upper)
            g.quad("paint", crown[i], crown[j], foot[j], foot[i], normal)
    for mat, w, low, high, gap in (("dark", .390, -.001, .023, .002),
                                   ("brake", .365, .004, .018, .004)):
        us = samples(-w, w, .075)
        for a, b in zip(us, us[1:]):
            g.quad(mat, point(a, 1, low, gap), point(b, 1, low, gap),
                   point(b, 1, high, gap), point(a, 1, high, gap), (0, 0, 1))


def _diffuser(g):
    face = end_surface(g, 1)
    rx, ry, cy = .168, .072, .282
    spans = [(-.756, 0), (-.673, 0), (-.522, 0), (-.326, 0)]
    spans += [(-rx * cos(pi * j / 14), ry * sin(pi * j / 14)) for j in range(15)]
    spans += [(.326, 0), (.522, 0), (.673, 0), (.756, 0)]
    last = None
    for x, dy in spans:
        edge = smooth(.575, .756, abs(x))
        top = .403 + .032 * edge
        depth = .029 - .021 * edge
        row = [face(x, y, gap) for y, gap in (
            (top, .002), (top - .019, depth), (cy + dy, depth),
            (cy - dy, depth), (.164, depth), (.148, .004), (.143, -.094))]
        if last:
            for i, mat in ((0, "dark"), (1, "carbon"), (3, "carbon"),
                           (4, "carbon"), (5, "dark")):
                g.quad(mat, last[i], row[i], row[i + 1], last[i + 1],
                       (0, -1, 0) if i == 5 else (0, 0, 1))
        last = row
    # The valance has a real oval cutout. The rolled tip turns back into a dark pipe.
    end_inset(g, 1, 1, 0, cy, ellipse(rx, ry, 28), [
        (.951, .906, .034, "dark"), (.921, .848, .060, "metal"),
        (.878, .756, .063, "chrome"), (.810, .650, .008, "#3b4142")],
        "#171c1e", base_gap=.029)
    for x in (-.467, -.285, .285, .467):
        outline = ((.265, .025), (.209, .047), (.151, .048), (.146, -.071))
        a = [face(x - .007, y, gap) for y, gap in outline]
        b = [(xx + .014, y, z) for xx, y, z in a]
        g.quad("carbon", *a, (-1, 0, 0))
        g.quad("carbon", *b, (1, 0, 0))
        g.quad("carbon", a[0], b[0], b[1], a[1], (0, 1, 0))
        g.quad("dark", a[1], b[1], b[2], a[2], (0, 0, 1))
        g.quad("dark", a[2], b[2], b[3], a[3], (0, -1, 0))


def _hatch(g):
    rear = (0, 0, 1)
    lens = [(-.208, -.006), (-.142, .019), (.111, .062), (.156, .054),
            (.160, .028), (.140, -.059), (.111, -.076), (.061, -.040), (-.146, -.039)]
    for side in (-1, 1):
        face = end_surface(g, 1, side)
        seam = [(.743, .909), (.727, .869), (.709, .777), (.690, .613),
                (.653, .554), (.557, .529), (0, .529)]
        stripe(g, "dark", seam, .007, face, .004, rear)
        end_inset(g, 1, side, .614, .839, lens, [
            (.987, .944, .015, "dark"), (.958, .854, .025, "#7b3640"),
            (.909, .743, .014, "#973042")], "#692735", max_step=.084)
        stripe(g, "brake", [(.438, .832), (.509, .847), (.628, .863),
                            (.748, .880), (.742, .849), (.725, .802)], .018, face, .028, rear)
        stripe(g, "reverse_lens", [(.499, .822), (.550, .824)], .012, face, .027, rear)
        stripe(g, "amber", [(.643, .834), (.700, .840)], .011, face, .027, rear)
        stripe(g, "brake", [(.577, .484), (.657, .482), (.712, .497)],
               .020, face, .013, rear)
    handle = [(-.112, .013), (-.090, .023), (.093, .023), (.114, .012),
              (.098, -.015), (-.088, -.016)]
    end_inset(g, 1, 1, 0, .779, handle, [
        (.953, .882, .015, "paint"), (.850, .667, .004, "dark")], "#343832")

    def window(u, z, gap):
        x, y, pz = g.cabin_top(z, u)
        return x, y + .46 * gap, pz + .89 * gap

    pivot = window(.43, 1.700, .008)
    knuckle = window(.43, 1.700, .029)
    joint = window(-.096, 1.649, .020)
    g.cylinder("dark", pivot, knuckle, .021, 10)
    g.beam("dark", knuckle, joint, .011)
    path = [(u, 1.643 - .014 * u) for u in (-.42, -.21, 0, .18)]
    for a, b in zip(path, path[1:]):
        g.beam("rubber", window(*a, .011), window(*b, .011), .008)


def detail(g):
    _bonnet(g)
    _nose(g)
    _diffuser(g)
    _hatch(g)
    _spoiler(g)
    for side in (-1, 1):
        _quarter_and_sill(g, side)
