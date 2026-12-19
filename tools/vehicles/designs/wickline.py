"""Wickline Step Van, a walk-in bread wagon carrying the Lark Bread livery."""

from math import asin, cos, hypot, pi, sin, sqrt

from coachwork import ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import (Profile, _glass_bands, _roof_stations, add, clamp, cross, divisions,
                      lerp, mul, oriented_normal, parametric, samples, smooth, stitch_rows, sub, unit)


ENTRY_FRONT, ENTRY_REAR = -1.50, -.53
HEADER = -2.715
GOLD, IVORY = "#d9ab66", "#fff1ce"
BAKED, CRUST = "#cf9254", "#9d6035"

SPEC = dict(
    id="wickline", name="Wickline Step Van", category="utility",
    length=6.47, width=2.19, height=2.84, radius=.395, tire=.231,
    axles=(-2.065, 1.842), clearance=.245, arch_radius=.443,
    paint="#f3deb4", accent="#653d2c", trim="#674c3d", rim=(8, .643, "steel"),
    arch_material="accent", rim_color="#ad9672", seats=(-2.113,), doors=(), pillars=(),
    windshield_end=HEADER, rear_glass_start=-1.588, side_glass_end=-1.760,
    wipers=False, rearview_mirror=False, front_plate_y=.593, rear_plate_y=.568,
    plate_text="LOAF37",
    body=[
        (-3.11, 1.014, 1.337, 1.389), (-2.94, 1.068, 1.360, 1.395),
        (-2.58, 1.076, 1.372, 1.397), (-2.065, 1.090, 1.375, 1.398),
        (-1.63, 1.075, 1.352, 1.383), (ENTRY_FRONT, 1.072, 1.343, 1.372),
        (-1.454, .649, .717, .733), (-.576, .649, .717, .733),
        (ENTRY_REAR, 1.076, 1.049, 1.083), (.35, 1.081, 1.055, 1.087),
        (1.842, 1.091, 1.065, 1.092), (2.83, 1.074, 1.056, 1.087),
        (3.08, 1.057, 1.045, 1.071),
    ],
    cabin=[
        (-2.997, 1.366, 1.389, .962, .952), (-2.912, 1.371, 1.725, .977, .958),
        (-2.803, 1.373, 2.145, .984, .965), (HEADER, 1.374, 2.409, .988, .969),
        (-2.46, 1.375, 2.433, .989, .981), (-1.74, 1.366, 2.431, .987, .982),
        (-1.588, 1.354, 2.407, .984, .974), (-1.552, 1.348, 1.372, .980, .973),
    ],
)

# The wagon has a single folded roof over the cab and the cargo floor.
# Half-width, crown height, and the drop to the rain gutter.
CROWN = Profile([
    (-2.39, 1.075, 2.839, .120), (2.65, 1.075, 2.839, .120),
    (2.93, 1.069, 2.823, .116), (3.08, 1.042, 2.784, .109),
])
RIBS = (1.261, 1.380, 1.499, 1.618, 2.390, 2.505, 2.620)


def _cap_section(z):
    """The elliptical forehead is tangent to the flat roof above the load."""
    if z >= -2.39:
        return (*CROWN(z), (0, 1, 0))
    start = .11
    c = sqrt(1 - start * start) * (-2.39 - z) / (-2.39 - HEADER)
    s = sqrt(1 - c * c)
    rise = (s - start) / (1 - start)
    width = 1.075 - .106 * (1 - rise) ** 2
    slope = .430 * sqrt(1 - start * start) * c / ((-2.39 - HEADER) * (1 - start) * s)
    length = hypot(1, slope)
    return width, 2.409 + .430 * rise, .063 + .057 * rise, (0, 1 / length, -slope / length)


def _roof(g, z, u):
    """From the broad roof panel (|u| <= 1) around the eave (1 < |u| <= 2)."""
    if z == HEADER:
        return g.cabin_top(HEADER, clamp(u, -1, 1))
    width, peak, drop, outward = _cap_section(z)
    roll = smooth(2.409, 2.77, peak)
    radius_x, radius_out = .148 * roll, (drop - .019) * roll
    angle = clamp(abs(u) - 1) * pi * .5
    x = min(abs(u), 1.) * (width - radius_x) + radius_x * sin(angle)
    fraction = (x if u >= 0 else -x) / width
    y = peak - (drop - radius_out) * abs(fraction) ** 2.6
    point = (fraction * width, y, z)
    if z < -2.46:
        root = g.cabin_top(HEADER, fraction)
        reference = (.969 * fraction, 2.409 - .063 * abs(fraction) ** 2.6, HEADER)
        point = add(point, mul(sub(root, reference), 1 - smooth(HEADER, -2.46, z)))
    elif z > 2.77:
        point = (point[0], y, z + (g.end_point(1, point[0], y)[2] - g.rear)
                 * smooth(2.77, g.rear, z))
    return sub(point, mul(outward, radius_out * (1 - cos(angle))))


def _eave(z):
    _, peak, drop = CROWN(z)
    return peak - drop


def _wall(g, side, z, y, gap=0):
    shoulder = g.body(z)[1]
    root = g.side_point(z, shoulder)[0]
    width = CROWN(z)[0]
    rise = clamp((y - shoulder) / (_eave(z) - shoulder))
    x = lerp(root, width, smooth(0, .145, rise)) + .008 * sin(pi * rise) ** 2
    if z >= ENTRY_REAR:
        run = smooth(ENTRY_REAR + .03, ENTRY_REAR + .19, z) * (1 - smooth(2.79, 3.02, z))
        distance = min(abs(y - rib) for rib in RIBS)
        if distance < .038:
            x += .017 * run * (1 - (distance / .038) ** 2) ** 2
    depth = z + (g.end_point(1, x, y)[2] - g.rear) * smooth(2.77, g.rear, z)
    return side * (x + gap), y, depth


def _cab_width(g, root, base, width, eave, y):
    # Carry the cantrail straight across the short, steep back of the window.
    # The opaque return below it tapers to the actual jamb on the deck.
    rail = max(2.35, base)
    rail_x = lerp(root, g.cabin_side(g.backlight, 1)[0], smooth(0, .18, rail - base))
    if y < rail:
        return lerp(root, rail_x, smooth(base, rail, y))
    return lerp(rail_x, width, smooth(rail, eave, y))


def _cab_panel(g, z, v, side):
    if z <= g.tailglass:
        low = g.cabin_side(z, 1, side)
    else:
        # Follow the deck the last five centimetres from the window frame to the door.
        joint = g.cabin_side(g.tailglass, 1, side)
        jamb = g.side_point(ENTRY_FRONT, g.body(ENTRY_FRONT)[1], side)
        t = smooth(g.tailglass, ENTRY_FRONT, z)
        low = g.deck_point(z, lerp(joint[0], jamb[0], t))
        rise = joint[1] - g.deck_point(g.tailglass, joint[0])[1]
        low = add(low, (0, rise * (1 - t), 0))
    edge = _roof(g, z, 2 * side)
    if z >= -2.39:
        y = lerp(low[1], edge[1], v)
        x = _cab_width(g, abs(low[0]), low[1], abs(edge[0]), edge[1], y)
        return side * x, y, lerp(low[2], edge[2], v)
    height = edge[1] - low[1]
    lower = add(low, (0, height / 3, 0))
    outward = _cap_section(z)[3]
    upper = sub(edge, mul(outward, height / 3 * (.25 + .75 * outward[1] ** 2)))
    t = 1 - v
    return tuple(t**3 * a + 3*t*t*v * b + 3*t*v*v * c + v**3 * d
                 for a, b, c, d in zip(low, lower, upper, edge))


def _entry_x(g, z, y):
    ends = []
    for jamb in (ENTRY_FRONT, ENTRY_REAR):
        shoulder = g.body(jamb)[1]
        if y <= shoulder:
            ends.append(g.side_point(jamb, y)[0])
        elif jamb == ENTRY_FRONT:
            ends.append(_cab_width(g, g.side_point(jamb, shoulder)[0], shoulder,
                                   CROWN(jamb)[0], _eave(jamb), y))
        else:
            ends.append(_wall(g, 1, jamb, y)[0])
    return lerp(*ends, (z - ENTRY_FRONT) / (ENTRY_REAR - ENTRY_FRONT))


def _roof_normal(g, z, u):
    # The fillet runs out at the corners of the windscreen. Its collapsed
    # vertices share one normal, taken from the first formed metal above it.
    if z == HEADER and abs(u) >= 1:
        z, u = z + .001, 1.65 if u > 0 else -1.65
    dz = sub(_roof(g, min(g.rear, z + .0002), u), _roof(g, max(HEADER, z - .0002), u))
    du = sub(_roof(g, z, min(2, u + .0002)), _roof(g, z, max(-2, u - .0002)))
    return unit(cross(dz, du))


def _envelope(g):
    # All header vertices meet the shared windscreen; the long flat roof needs
    # only a few sections. Extra rings follow the short radius above the cab.
    half = [0, .23, .46, .69, .85, 1] + samples(1, 2, 1/7)[1:]
    us = [-u for u in reversed(half[1:])] + half
    shared = [z for z in _roof_stations(g, False) if z >= HEADER]
    start = asin(.11)
    nose = [HEADER + (-2.39 - HEADER) * (1 - cos(a) / cos(start))
            for a in samples(start, pi/2, .085)[1:-1]]
    zs = sorted({*nose, *(z for z in shared if HEADER < z < -2.39), -2.39,
                 ENTRY_FRONT, ENTRY_REAR, .64, 1.842, 2.65, 2.77, 2.83, 2.93, 3.005, g.rear})
    cab_stations = sorted({*shared, *(z for z in zs if z <= ENTRY_FRONT), -1.53})
    for side in (-1, 1):
        normal = (side, 0, 0)
        first = [(u, _roof(g, HEADER, side * u), _roof_normal(g, HEADER, side * u))
                 for u in _glass_bands(False)]
        roof = [[(_roof(g, z, side * u), _roof_normal(g, z, side * u)) for u in half] for z in zs]
        stitch_rows(g, "paint", (side, 1, -1), first, [(u, *v) for u, v in zip(half, roof[0])])
        g.sheet("paint", roof, lambda p: (side, 1, -1 if p[2] < -2.39 else 0))
        cab_strip = []
        for z in cab_stations:
            row = []
            for v in (0, .18, .4, .64, .77, .87, .945, 1):
                p = _cab_panel(g, z, v, side)
                if v == 1 or z == HEADER:
                    n = _roof_normal(g, z, 2 * side)
                else:
                    dz = sub(_cab_panel(g, min(ENTRY_FRONT, z + .0002), v, side),
                             _cab_panel(g, max(HEADER, z - .0002), v, side))
                    dv = sub(_cab_panel(g, z, min(1, v + .0002), side),
                             _cab_panel(g, z, max(0, v - .0002), side))
                    n = oriented_normal(dz, dv, normal)
                row.append((p, n))
            cab_strip.append(row)
        g.sheet("paint", cab_strip, normal)
        # The left skirt is continuous. The curb side carries just the door header.
        ys = ((g.sill, .40, .78, 1.05, 1.21, 1.35, 1.56, 2.05, 2.35) if side < 0 else ())
        ys += (2.43, 2.52, 2.62, _eave(0))
        def at(z, y):
            return side * _entry_x(g, z, y), y, z
        parametric(g, "paint", [ENTRY_FRONT, ENTRY_REAR], ys, at, normal)

        # These are the corrugated sheets themselves. Both ends of every bead
        # flatten out where the folded skin is riveted to the corner posts.
        levels = [1.171, 1.197, 1.74, 2.05, 2.29]
        levels += [rib + offset for rib in RIBS for offset in (-.038, -.018, 0, .018, .038)]
        wall = []
        sheets = divisions([z for z in zs if z >= ENTRY_REAR] + [-.46, -.34, 2.79, 2.90, 3.02], .65)
        for z in sheets:
            row = []
            for y in [g.body(z)[1], *sorted(levels), _eave(z)]:
                p = _wall(g, side, z, y)
                if y == _eave(z):
                    n = _roof_normal(g, z, 2 * side)
                else:
                    dz = sub(_wall(g, side, min(g.rear, z + .0002), y),
                             _wall(g, side, max(ENTRY_REAR, z - .0002), y))
                    dy = sub(_wall(g, side, z, y + .0002), _wall(g, side, z, y - .0002))
                    n = oriented_normal(dz, dy, normal)
                row.append((p, n))
            wall.append(row)
        g.sheet("paint", wall, normal)
        # Turn the side around the rear frame and close up to the rolled eave.
        last = [p for p, _ in wall[-1]]
        for a, b in zip(last, last[1:]):
            mid_a, mid_b = g.end_point(1, 0, a[1]), g.end_point(1, 0, b[1])
            g.quad("paint", mid_a, a, b, mid_b, (0, 0, 1))
    for u, v in zip(us, us[1:]):
        a, b = _roof(g, g.rear, u), _roof(g, g.rear, v)
        g.quad("paint", g.end_point(1, a[0], _eave(g.rear)), a, b,
               g.end_point(1, b[0], _eave(g.rear)), (0, 0, 1))


def _steps(g):
    a, b = ENTRY_FRONT, ENTRY_REAR
    for z, facing in ((a, 1), (b, -1)):
        ys = (g.sill, .51, .742, 1.055, 1.343, 1.76, 2.43)
        for low, high in zip(ys, ys[1:]):
            outside_low, outside_high = _entry_x(g, z, low), _entry_x(g, z, high)
            g.quad("paint", (outside_low, low, z), (outside_high, high, z),
                   (.60, high, z + facing * .042), (.60, low, z + facing * .042),
                   (0, 0, facing))
    g.quad("leather", (1.075, 2.43, a), (1.075, 2.43, b),
           (.59, 2.43, b), (.59, 2.43, a), (0, -1, 0))
    for x0, x1, y, bottom in ((.943, 1.092, .307, .245), (.744, .946, .517, .304),
                              (.602, .747, .741, .515)):
        center = (a + b) * .5
        g.box("carbon", ((x0 + x1) / 2, y - .018, center),
              (x1 - x0, .036, b - a - .078), .012)
        g.box("metal", (x1 - .014, (y + bottom) / 2 - .012, center),
              (.022, y - bottom - .018, b - a - .086))
        for x in (x1 - .032, x1 - .072):
            g.box("rubber", (x, y + .002, center), (.009, .004, b - a - .110))
    center = (a + b) / 2
    g.box("carbon", (-.153, .739, center), (1.522, .022, b - a - .057))
    g.box("#886b4d", (-.968, 1.535, center), (.053, 1.60, b - a - .054))
    for y in (1.16, 1.55):
        g.box("metal", (-.715, y, center), (.496, .032, b - a - .100), .009)
        g.box(CRUST, (-.474, y + .034, center), (.018, .045, b - a - .092))
        for offset in (-.253, 0, .253):
            g.ellipsoid(BAKED, (-.700, y + .096, center + offset), (.170, .077, .099), 10, 5)
    z = a + .092
    rail = [(.888, .730, a + .015), (.902, .775, z), (.902, 2.105, z), (.888, 2.153, a + .015)]
    for p, q in zip(rail, rail[1:]):
        g.beam(GOLD, p, q, .019)
    # The folding entry leaves stow against the rear jamb.
    for x0, x1, z0, z1 in ((.640, .813, b - .038, b - .116), (.813, 1.010, b - .116, b - .041)):
        for y0, y1, mat in ((.749, 1.285, "accent"), (1.285, 1.321, "dark"),
                            (1.321, 2.299, "glass"), (2.299, 2.388, "accent")):
            g.quad(mat, (x0, y0, z0), (x1, y0, z1), (x1, y1, z1),
                   (x0, y1, z0), (0, 0, -1))
        g.beam("metal", (x0, .749, z0), (x0, 2.388, z0), .012)


# Single-stroke capitals for the wagon's sign painter.
GLYPHS = {
    "L": [[(0, 1), (0, 0), (.69, 0)]],
    "A": [[(0, 0), (.27, 1), (.48, 1), (.78, 0)], [(.14, .40), (.64, .40)]],
    "R": [[(0, 0), (0, 1), (.45, 1), (.67, .84), (.67, .57), (.44, .44), (0, .44)],
          [(.37, .44), (.76, 0)]],
    "K": [[(0, 0), (0, 1)], [(.73, 1), (.06, .46), (.73, 0)]],
    "B": [[(0, 0), (0, 1), (.43, 1), (.64, .86), (.64, .66), (.45, .52), (0, .52)],
          [(.42, .52), (.70, .39), (.70, .16), (.47, 0), (0, 0)]],
    "E": [[(.71, 1), (0, 1), (0, 0), (.71, 0)], [(0, .48), (.58, .48)]],
    "D": [[(0, 0), (0, 1), (.38, 1), (.68, .80), (.68, .20), (.38, 0), (0, 0)]],
}


def _sign(g, side):
    normal = (side, 0, 0)

    def board(u, v, gap):
        return _wall(g, side, 1.280 - side * u, 1.994 + v, gap)

    half = [(0, .292), (1.245, .292), (1.298, .232), (1.380, .232),
            (1.380, .167), (1.485, .167), (1.485, -.167), (1.380, -.167),
            (1.380, -.232), (1.298, -.232), (1.245, -.292), (0, -.292)]
    contour = half + [(-x, y) for x, y in reversed(half[1:-1])]
    patch(g, "accent", contour, board, .004, normal, max_step=.36)
    stripe(g, GOLD, [(x * .978, y * .903) for x, y in contour], .013, board,
           .010, normal, closed=True, max_step=.30)
    loaf = [(-1.278, -.042), (-1.268, .019), (-1.206, .089), (-1.103, .132),
            (-.984, .145), (-.866, .126), (-.765, .077), (-.718, .021),
            (-.707, -.042), (-.762, -.102), (-1.220, -.102)]
    patch(g, GOLD, loaf, board, .013, normal)
    for x in (-1.165, -1.024, -.888):
        stripe(g, "accent", [(x - .041, .017), (x - .012, .057), (x + .038, .085)],
               .019, board, .017, normal)
    stripe(g, IVORY, [(-1.210, -.137), (-.776, -.137)], .018, board, .013, normal)
    cursor, scale = -.585, .231
    for letter in "LARK BREAD":
        if letter == " ":
            cursor += .075
            continue
        for stroke in GLYPHS[letter]:
            path = [(cursor + x * scale, -.115 + y * scale) for x, y in stroke]
            stripe(g, IVORY, path, .024, board, .014, normal)
        cursor += .218


def _nose(g):
    grille = [(-.490, .143), (-.454, .209), (-.306, .242), (.306, .242),
              (.454, .209), (.490, .143), (.459, -.134), (.394, -.205),
              (.279, -.237), (-.279, -.237), (-.394, -.205), (-.459, -.134)]
    end_inset(g, -1, 1, 0, .972, grille,
              [(.998, 1, .023, "accent"), (.962, .937, .041, "chrome"),
               (.913, .865, .019, "metal")], "dark")
    front = end_surface(g, -1)
    for i in range(-4, 5):
        x = i * .087
        height = .189 - .023 * abs(i / 4) ** 2
        stripe(g, "metal", [(x * .91, .973 - height), (x, .978), (x * 1.04, .973 + height)],
               .024 if i else .039, front, .030, (0, 0, -1))
    for side in (-1, 1):
        end_inset(g, -1, side, .773, 1.031, ellipse(.136, .139, 24),
                  [(1, 1, .032, "paint"), (.914, .914, .054, "chrome"),
                   (.816, .816, .052, "rubber"), (.746, .746, .048, "metal"),
                   (.556, .556, .070, "lamp")], "lamp")
        end_inset(g, -1, side, .773, .801, ellipse(.070, .045, 18),
                  [(.996, .994, .017, "metal"), (.812, .781, .030, "chrome"),
                   (.726, .673, .037, "amber")], "amber")
        for dx in (-.042, -.016, .016, .042):
            h = .052 if abs(dx) < .02 else .037
            stripe(g, "#c8d0bb", [(.773 + dx, 1.031 - h), (.773 + dx, 1.031 + h)],
                   .0055, end_surface(g, -1, side), .073, (0, 0, -1))
    crest = [(-.235, .006), (-.208, .032), (-.085, .032), (0, .065), (.085, .032),
             (.208, .032), (.235, .006), (.081, .004), (0, -.037), (-.081, .004)]
    end_inset(g, -1, 1, 0, 1.278, crest,
              [(.989, .969, .018, "metal"), (.852, .748, .022, "accent")], GOLD)
    last = None
    for x in (-.974, -.923, -.74, -.42, 0, .42, .74, .923, .974):
        turn = .100 * smooth(.77, .98, abs(x))
        row = [(x, y, front(x, y, d)[2] + turn)
               for y, d in ((.350, .023), (.371, .085), (.408, .111), (.483, .105), (.512, .044))]
        if last:
            for j, mat in enumerate(("dark", "metal", "chrome", "metal")):
                g.quad(mat, last[j], row[j], row[j + 1], last[j + 1], (0, 0, -1))
        last = row


def _windscreen(g):
    def pane(z, u, gap):
        x, y, zz = g.cabin_top(z, u)
        return x, y, zz - gap

    knots = divisions([g.cowl, -2.912, -2.803, HEADER], .050)
    for a, b in zip(knots, knots[1:]):
        for u, v, gap, mat in ((-.027, .027, .009, "rubber"), (-.014, .014, .013, "metal")):
            g.quad(mat, pane(a, u, gap), pane(a, v, gap), pane(b, v, gap), pane(b, u, gap),
                   (0, 0, -1))
    for s in (-1, 1):
        pivot = pane(-2.738, s * .69, .022)
        hinge = pane(-2.854, s * .55, .032)
        socket = pane(-2.887, s * .48, .035)
        g.beam("metal", pivot, hinge, .009)
        g.beam("dark", hinge, socket, .008)
        g.beam("rubber", pane(-2.942, s * .28, .039), socket, .008)
        g.beam("rubber", socket, pane(-2.831, s * .69, .039), .008)
        for t in (0, .975):
            a, b = g.cabin_side(-2.23, t, s, .004), g.cabin_side(-2.23, .50, s, .009)
            g.beam("metal", a, b, .011)
    for u in (-.91, -.19, 0, .19, .91):
        _clearance_lamp(g, u)


def _clearance_lamp(g, u):
    # Each oval seats along the local radius of the brow. The lens continues
    # out of its rolled bezel, including on the two swept outer corners.
    z = -2.678
    outward = _roof_normal(g, z, u)
    du = .060 * .0004 / hypot(*sub(_roof(g, z, u + .0002), _roof(g, z, u - .0002)))
    dz = .032 * .0004 / hypot(*sub(_roof(g, z + .0002, u), _roof(g, z - .0002, u)))

    def point(a, theta):
        scale = cos(a)
        skin = _roof(g, z + dz * scale * sin(theta), u + du * scale * cos(theta))
        return add(skin, mul(outward, .036 * sin(a) - .007))

    previous = None
    for a, mat in ((.13, "rubber"), (.28, "rubber"), (.50, "metal"), (.64, "chrome"),
                   (.71, "rubber"), (.87, "amber"), (1.11, "amber"), (1.35, "amber"), (pi/2, "amber")):
        row = []
        for j in range(24):
            theta = j * pi/12
            n = outward
            if a < pi/2:
                da = sub(point(a + .0002, theta), point(a - .0002, theta))
                dt = sub(point(a, theta + .0002), point(a, theta - .0002))
                n = unit(cross(da, dt))
            row.append((point(a, theta), n))
        if previous:
            for j in range(len(row)):
                k = (j + 1) % len(row)
                points, normals = zip(previous[j], row[j], row[k], previous[k])
                g.quad(mat, *points, add(normals[0], normals[2]), normals)
        previous = row


def _tail(g):
    frame = [(-.821, .708), (-.813, 2.378), (-.766, 2.475), (-.701, 2.501),
             (.701, 2.501), (.766, 2.475), (.813, 2.378), (.821, .708)]
    rear = end_surface(g, 1)
    patch(g, "dark", frame, rear, .009, (0, 0, 1), max_step=.29)
    stripe(g, "metal", frame, .032, rear, .029, (0, 0, 1), closed=True)
    # A single curved-slat shutter rolls into the space above the bread racks.
    for i in range(10):
        y = .748 + i * .165
        last = None
        for x in (-.773, -.59, -.30, 0, .30, .59, .773):
            row = [rear(x, y + h, depth) for h, depth in
                   ((0, .015), (.012, .027), (.076, .034), (.147, .029), (.159, .020))]
            if last:
                for j, mat in enumerate(("metal", "paint", "paint", "metal")):
                    g.quad(mat, last[j], row[j], row[j + 1], last[j + 1], (0, 0, 1))
            last = row
    for s in (-1, 1):
        for y, size, light in ((1.228, .081, "brake"), (1.025, .060, "amber"), (.856, .057, "reverse_lens")):
            end_inset(g, 1, s, .921, y, ellipse(size, size, 18),
                      [(1, 1, .019, "rubber"), (.88, .88, .031, "chrome"),
                       (.74, .74, .047, light)], light)
        p = rear(s * .575, .857, .055)
        q = rear(s * .420, .857, .055)
        g.beam("dark", rear(s * .575, .857, .027), p, .010)
        g.beam("metal", p, q, .014)
        g.beam("dark", q, rear(s * .420, .857, .027), .010)
        g.box("dark", (s * .585, .330, 3.018), (.083, .115, .318), .012)
    g.box("metal", (0, .373, 3.111), (1.718, .076, .275), .024)
    for z in (3.115, 3.154, 3.193):
        g.box("rubber", (0, .413, z), (1.62, .006, .012))


def detail(g):
    _envelope(g)
    _steps(g)
    _nose(g)
    _windscreen(g)
    _tail(g)
    for side in (-1, 1):
        normal = (side, 0, 0)
        surface = side_surface(g, side)
        for a, b in ((-2.945, ENTRY_FRONT), (ENTRY_REAR, 2.986)):
            for y, width, gap, mat in ((.965, .089, .005, "accent"), (1.034, .015, .007, GOLD)):
                stripe(g, mat, [(a, y), (b, y)], width, surface, gap, normal, max_step=.10)
        if side < 0:
            def bridge(z, y, gap):
                return side * (_entry_x(g, z, y) + gap), y, z
            for y, width, gap, mat in ((.965, .089, .005, "accent"), (1.034, .015, .007, GOLD)):
                stripe(g, mat, [(ENTRY_FRONT, y), (ENTRY_REAR, y)], width, bridge, gap, normal)
        _sign(g, side)
