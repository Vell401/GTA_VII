"""Nacre Barchetta, a front-engined coastal speedster with individual flyscreens."""
from math import asin, cos, exp, pi, sin, sqrt, tau

from coachwork import (deck_surface, distant_flanks, distant_side_surface, ellipse, end_inset,
                       end_surface, patch, side_surface, stripe)
from geometry import Profile, add, clamp, cross, divisions, lerp, mul, parametric, samples, sub, unit


SPEC = dict(
    id="nacre_barchetta", name="Nacre Barchetta", category="supercar",
    length=4.32, width=1.82, height=1.075, radius=.321, tire=.213,
    axles=(-1.265, 1.235), track=1.515, rim=(12, .706, "mesh"),
    paint="#eee9dc", accent="#39675e", trim="#457167", caliper="#746c56",
    roof="open", clearance=.138, arch_radius=.356, wipers=False,
    # The glazing consists of two separately curved panes on the scuttle.
    windshield_end=-.340, seats=(.351,), doors=(), plate_text="NCR217",
    rear_plate_y=.392, deck_open=[(-.340, .754, .536)],
    body=[
        (-2.160, .663, .550, .505), (-2.087, .718, .593, .530),
        (-1.968, .778, .642, .559), (-1.806, .839, .697, .592),
        (-1.585, .883, .762, .631), (-1.330, .901, .806, .670),
        (-1.120, .895, .810, .696), (-.927, .883, .794, .711),
        (-.700, .854, .770, .727), (-.492, .834, .755, .738),
        (-.340, .823, .737, .732), (-.180, .811, .696, .678),
        (-.030, .804, .647, .630), (.152, .804, .610, .591),
        (.300, .812, .604, .583), (.447, .829, .638, .606),
        (.613, .857, .711, .674), (.754, .877, .776, .739),
        (.909, .892, .837, .771), (1.082, .906, .875, .789),
        (1.270, .910, .883, .797), (1.494, .898, .851, .779),
        (1.725, .864, .798, .741), (1.933, .802, .727, .686),
        (2.079, .723, .648, .620), (2.160, .661, .590, .574),
    ],
    cabin=[
        (-.340, .738, .744, .625, .625), (-.230, .710, .716, .682, .680),
        (-.080, .658, .665, .713, .712), (.070, .609, .616, .731, .730),
        (.220, .585, .592, .735, .733), (.360, .590, .597, .724, .722),
        (.490, .641, .648, .704, .702), (.610, .696, .702, .669, .667),
        (.700, .739, .745, .611, .610), (.754, .759, .765, .549, .548),
    ],
)


def flank(z, t):
    door = exp(-((z - .10) / .64) ** 4 - ((t - .56) / .24) ** 2)
    outlet = exp(-((z + .646) / .222) ** 2 - ((t - .67) / .21) ** 2)
    return -.048 * door - .037 * outlet


def _flyscreen(g, side):
    def foot(angle):
        u = sin(angle)
        z = -.473 + .123 * u * u + .034 * u
        x = side * (.355 + .299 * u)
        _, y, _ = g.deck_point(z, x)
        if z > g.cowl:
            y = g.cabin_side(z, 0)[1]
        return x, y, z

    def pane(angle, t):
        u, crown = sin(angle), max(0, cos(angle))
        x, y, z = foot(angle)
        lift = .031 + .192 * crown * (1 - .07 * u)
        rake = .017 + .110 * crown
        return x + side * .009 * u * t, y + .009 + lift * t, z + rake * t

    arc = samples(-pi / 2, pi / 2, pi / 18)
    parametric(g, "glass", arc, (0, .45, 1), pane, (0, .5, -1))
    last = None
    for angle in arc:
        x, y, z = foot(angle)
        crown = pane(angle, 1)
        row = [(x, y + .002, z - .026), (x, y + .013, z - .010),
               pane(angle, .031), pane(angle, 0), (x, y + .002, z + .018)]
        if last:
            for j, mat in enumerate(("paint", "metal", "rubber", "dark")):
                g.quad(mat, last[j], row[j], row[j + 1], last[j + 1], (0, 1, -.2))
            g.beam("chrome", last[-1], crown, .0045)
        last = row + [crown]


def _cockpit(g):
    floor = .178
    for side in (-1, 1):
        previous = None
        for z in divisions(g.cabin.z, .105):
            x, y, _ = g.cabin_side(z, 0, side)
            row = [(x, y, z), (x - side * .014, y + .008, z),
                   (x - side * .033, y + .004, z), (x - side * .044, y - .018, z),
                   (x - side * .046, y - .064, z), (x - side * .045, floor + .073, z),
                   (x - side * .069, floor, z), (0, floor, z)]
            if previous:
                for j, mat in enumerate(("leather", SPEC["trim"], "leather", SPEC["trim"],
                                         "leather", "dark", "rubber")):
                    g.quad(mat, previous[j], row[j], row[j + 1], previous[j + 1],
                           (-side, 1 if j in (0, 1, 2, 6) else 0, 0))
            previous = row
    for z, facing in ((g.cowl, 1), (g.tailglass, -1)):
        width, top, _ = g.cabin_side(z, 0)
        g.quad("leather", (-width, top, z), (width, top, z),
               (width - .066, floor, z), (-width + .066, floor, z), (0, 0, facing))


def _headrest_fairing(g, side):
    # Each padded brow stays behind its seat, then tapers towards the centre of the tail.
    form = Profile([
        (.754, .350, .179, .195), (.801, .351, .199, .254),
        (.897, .349, .205, .298), (.998, .345, .201, .277),
        (1.155, .334, .181, .205), (1.342, .316, .145, .132),
        (1.527, .292, .092, .061), (1.666, .276, .045, .019),
        (1.754, .269, .010, .002),
    ])

    def crest(z, angle):
        centre, width, rise = form(z)
        return g.deck_point(z, side * (centre + width * sin(angle)),
                            -.004 + rise * max(0, cos(angle)) ** .84)

    arc = samples(-pi / 2, pi / 2, pi / 16)
    parametric(g, "paint", divisions(form.z, .09), arc, crest, (0, 1, 0))
    z = form.z[0]
    center_x, width, _ = form(z)
    last = None
    for angle in arc:
        brim = crest(z, angle)
        x = side * (center_x + .82 * width * sin(angle))
        base = g.deck_point(z, x, -.003)
        pad = (x, lerp(base[1], brim[1], .84), z - .011)
        row = brim, pad, base
        if last:
            g.quad("paint", last[0], brim, pad, last[1], (0, 0, -1))
            g.quad(SPEC["trim"], last[1], pad, base, last[2], (0, 0, -1))
        last = row


def _projector(g, side):
    # An inclined aperture at the cut end of a pontoon. The pod intersects the
    # bonnet progressively until its crest disappears into the front wing.
    form = Profile([
        (-2.015, .540, .152, .085, .083, .61), (-1.953, .555, .164, .059, .099, .54),
        (-1.834, .587, .172, .017, .117, .40), (-1.680, .625, .157, -.012, .120, .23),
        (-1.452, .659, .132, -.034, .111, .10), (-1.244, .685, .102, -.036, .081, .04),
        (-1.024, .698, .066, -.024, .044, 0), (-.841, .685, .025, -.016, .012, 0),
    ])

    def rounded(z, angle):
        cx, width, height, radius, pitch = form(z)
        u, v = width * cos(angle), radius * sin(angle)
        return g.deck_point(z + pitch * v + .135 * u, side * (cx + u), height + v)

    angles = samples(-pi / 2, 3 * pi / 2, tau / 24)
    previous = None
    for z in divisions(form.z, .11):
        # Return the pod 4 mm into the bonnet skin around its exposed contour.
        # A complete elliptical tube would hang below the wheel-well liner.
        _, _, height, radius, _ = form(z)
        edge = asin(clamp((-.004 - height) / radius, -1, 1))
        row = []
        for angle in angles:
            a = clamp(angle, edge, pi - edge)
            da = sub(rounded(z, a + .001), rounded(z, a - .001))
            dz = sub(rounded(z + .001, a), rounded(z - .001, a))
            row.append((rounded(z, a), unit(mul(cross(da, dz), side))))
        if previous:
            for i in range(len(row) - 1):
                points, normals = zip(previous[i], previous[i + 1], row[i + 1], row[i])
                g.quad("paint", *points, add(normals[0], normals[2]), normals=normals)
        previous = row

    z = form.z[0]
    center, wx, height, wy, pitch = form(z)
    front = (side * .14, .61, -1)

    def face(u, v, depth):
        x, y, pz = g.deck_point(z + pitch * v + .135 * u, side * (center + u), height + v)
        return x, y + .43 * depth, pz - depth

    outline = ellipse(wx, wy, 24)
    outer = [face(u, v, 0) for u, v in outline]
    for scale, depth, mat in ((.965, .008, "chrome"), (.905, .009, "dark"),
                               (.833, -.008, "metal"), (.800, -.013, "#283a3b")):
        inner = [face(scale * u, scale * v, depth) for u, v in outline]
        for i in range(len(outer)):
            j = (i + 1) % len(outer)
            g.quad(mat, outer[i], outer[j], inner[j], inner[i], front)
        outer = inner
    patch(g, "#273536", [(u * .800, v * .800) for u, v in outline], face, -.013, front)
    guide = [(.108 * cos(a), .051 * sin(a)) for a in samples(.28, tau - .62, .20)]
    stripe(g, "lamp", guide, .009, face, -.003, front)

    optic = ellipse(.052, .044, 20)
    previous = [face(-.026 + u, v, -.010) for u, v in optic]
    for scale, depth, mat in ((.89, -.003, "chrome"), (.70, .004, "lamp"),
                               (.38, .011, "lamp"), (0, .014, "lamp")):
        row = [face(-.026 + scale * u, scale * v, depth) for u, v in optic]
        for i in range(len(row)):
            j = (i + 1) % len(row)
            g.quad(mat, previous[i], previous[j], row[j], row[i], front)
        previous = row
    patch(g, "amber", [(.075 + u, v - .003) for u, v in ellipse(.020, .013, 12)],
          face, -.003, front)


def _nose(g):
    forward = (0, 0, -1)
    mouth_y = .338
    end_inset(g, -1, 1, 0, mouth_y, ellipse(.391, .110, 30),
              [(.982, .956, .019, "paint"), (.951, .865, .029, "chrome"),
               (.899, .739, .009, "dark")], "#162223", max_step=.085)
    face = end_surface(g, -1)
    for i in range(-5, 6):
        x = i * .058
        h = .078 * sqrt(1 - (x / .349) ** 2)
        stripe(g, "metal", [(x * .985, mouth_y - h), (x, mouth_y),
                            (x * .985, mouth_y + h)], .008, face, .013, forward)
    for offset in (-.033, .018):
        w = .347 * sqrt(1 - (offset / .080) ** 2)
        stripe(g, "dark", [(-w, mouth_y + offset), (0, mouth_y + offset + .004),
                           (w, mouth_y + offset)], .009, face, .017, forward)

    spear = Profile([(-2.083, .001), (-1.860, .012), (-1.460, .022),
                     (-.940, .030), (-.540, .032), (-.401, .020)])
    last = None
    for z in divisions(spear.z, .12):
        w = spear(z)[0]
        row = [g.deck_point(z, x, .004) for x in (-w, 0, w)]
        if last:
            for j in (0, 1):
                g.quad("accent", last[j], row[j], row[j + 1], last[j + 1], (0, 1, 0))
        last = row


def _flank_fittings(g, side, distant=False):
    face = distant_side_surface(g, side) if distant else side_surface(g, side)
    normal = (side, 0, 0)
    vent = [(-.840, .541), (-.805, .581), (-.737, .598), (-.580, .592),
            (-.434, .567), (-.480, .545), (-.693, .509), (-.789, .512)]
    if distant:
        patch(g, "#263734", vent, face, .018, normal, max_step=.24)
        return
    patch(g, "#263734", vent, face, .007, normal, max_step=.065)
    stripe(g, "metal", vent, .008, face, .012, normal, closed=True, max_step=.065)
    for z in (-.756, -.686, -.616):
        stripe(g, "metal", [(z, .526 + (z + .756) * .14),
                            (z + .044, .587 - (z + .756) * .04)],
               .012, face, .016, normal, max_step=.06)
    a, b = -.285, .577
    seam = [(a, g.body(a)[1] - .012), (-.269, .583), (-.234, .424), (-.179, .331),
            (-.091, .299), (.328, .294), (.425, .310), (.476, .356), (.521, .460),
            (.551, .571), (b, g.body(b)[1] - .010)]
    stripe(g, "dark", seam, .006, face, .004, normal, max_step=.055)
    latch = [(.440, .551), (.469, .556), (.509, .566)]
    stripe(g, "dark", latch, .023, face, .006, normal)
    stripe(g, "chrome", latch, .011, face, .012, normal)
    bonnet = deck_surface(g, side)
    stripe(g, "dark", [(-1.970, .313), (-1.727, .359), (-1.422, .411),
                       (-1.087, .445), (-.782, .478), (-.563, .484), (-.493, .467)],
           .005, bonnet, .004, (0, 1, 0), max_step=.065)


def _tail(g, side):
    rear = (0, 0, 1)
    face = end_surface(g, 1, side)
    cx, cy = .458, .465
    end_inset(g, 1, side, cx, cy, ellipse(.141, .064, 24),
              [(.978, .938, .014, "paint"), (.938, .846, .020, "chrome"),
               (.862, .747, .009, "dark")], "#481c27", max_step=.070)
    ring = [(cx + u, cy + v) for u, v in ellipse(.105, .036, 24)]
    stripe(g, "brake", ring, .014, face, .018, rear, closed=True)
    patch(g, "brake", [(cx - .021 + u, cy + v) for u, v in ellipse(.055, .019, 16)],
          face, .019, rear)
    patch(g, "amber", [(cx + .063 + u, cy + v) for u, v in ellipse(.016, .012, 12)],
          face, .018, rear)
    end_inset(g, 1, side, .326, .228, ellipse(.060, .034, 18),
              [(.98, .93, .013, "dark"), (.89, .80, .030, "chrome"),
               (.77, .70, .007, "dark")], "#161d1e")
    bonnet = deck_surface(g, side)
    tail_seam = [(.837, .586), (1.067, .647), (1.363, .665), (1.653, .624),
                 (1.863, .513), (1.979, .330), (2.015, .137), (2.017, 0)]
    stripe(g, "dark", tail_seam, .006, bonnet, .004, (0, 1, 0), max_step=.07)


def detail(g, sides=True):
    _cockpit(g)
    _nose(g)
    for side in (-1, 1):
        _flyscreen(g, side)
        _headrest_fairing(g, side)
        _projector(g, side)
        if sides:
            _flank_fittings(g, side)
        _tail(g, side)
    deck = deck_surface(g)
    for material, radius, gap in (("dark", .067, .004), ("chrome", .060, .009),
                                  ("metal", .052, .013)):
        cap = [(1.485 + u, .714 + v) for u, v in ellipse(radius, radius, 20)]
        patch(g, material, cap, deck, gap, (0, 1, 0))
    stripe(g, "chrome", [(1.450, .714), (1.520, .714)], .013,
           deck, .018, (0, 1, 0))


def distant(g):
    distant_flanks(g, detail, _flank_fittings)
