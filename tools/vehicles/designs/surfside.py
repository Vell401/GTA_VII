"""Surfside Microbus, a split-screen beach coach with a rear-mounted engine."""
from math import acos, cos, hypot, sin, sqrt

from coachwork import ellipse, end_inset, end_surface, patch, side_surface, stripe
from fittings import build_fittings
from geometry import (Geometry, Profile, _roof_normal, _roof_stations, _window_heights,
                      _window_normal, body_stations, build_deck, build_ends, build_fenders,
                      canopy_top, cross, lerp, samples, smooth, stitch_rows, sub, unit)


SPEC = dict(
    id="surfside", name="Surfside Microbus", category="van",
    length=4.57, width=1.81, height=2.14, radius=.326, tire=.183,
    axles=(-1.235, 1.220), track=1.532, rim=(10, .567, "steel"),
    paint="#299c96", accent="#f1dfb2", trim="#a66c49", rim_color="#e8d6b1",
    clearance=.254, arch_radius=.365, plate_text="SURF63",
    front_plate_y=.556, rear_plate_y=.813, wipers=False,
    seats=(-1.380, -.284, .877), doors=(-1.875, -1.055), pillars=(),
    windshield_end=-1.795, rear_glass_start=1.879, side_glass_end=1.948,
    body=[
        (-2.192, .757, 1.224, 1.266), (-2.142, .805, 1.242, 1.276),
        (-2.011, .861, 1.259, 1.287), (-1.805, .892, 1.269, 1.295),
        (-1.235, .905, 1.267, 1.294), (-.610, .896, 1.261, 1.288),
        (.238, .894, 1.261, 1.288), (1.220, .905, 1.268, 1.295),
        (1.779, .897, 1.268, 1.294), (2.035, .863, 1.260, 1.287),
        (2.140, .818, 1.246, 1.277), (2.194, .770, 1.231, 1.270),
    ],
    cabin=[
        (-2.012, 1.266, 1.276, .800, .793), (-1.963, 1.270, 1.463, .820, .804),
        (-1.897, 1.272, 1.698, .832, .807), (-1.795, 1.273, 1.890, .839, .805),
        (-1.671, 1.274, 1.934, .845, .809), (-1.236, 1.272, 1.954, .850, .817),
        (-.524, 1.268, 1.961, .842, .819), (.450, 1.268, 1.963, .842, .820),
        (1.240, 1.273, 1.958, .850, .818), (1.677, 1.273, 1.946, .844, .813),
        (1.879, 1.270, 1.905, .831, .802), (1.979, 1.269, 1.718, .818, .790),
        (2.062, 1.263, 1.438, .788, .763), (2.102, 1.259, 1.270, .765, .754),
    ],
)

# The tip and the two swept arms of the paint break meet the belt on either flank.
NOSE_LINE = Profile([(0, .665), (.09, .684), (.32, .814), (.62, 1.003),
                     (.84, 1.094), (1, 1.111)])
POSTS = (-1.055, -.458, .113, .681, 1.245)


def _belt(z):
    return 1.111 + .008 * smooth(-1.98, -1.64, z) - .014 * smooth(1.43, 1.99, z)


def _two_tone(g):
    """Split the original stamped steel faces at the paint break."""
    skin = g.parts.pop("paint")
    height = []
    for x, y, z in skin.positions:
        if z < -1.98:
            u = min(abs(x) / g.side_point(g.front, y)[0], 1.)
            height.append(y - NOSE_LINE(u)[0])
        else:
            height.append(y - _belt(z))

    def split(vertices, level):
        lower, upper = [], []
        for i, current in enumerate(vertices):
            following = vertices[(i + 1) % len(vertices)]
            if current[2] <= level:
                lower.append(current)
            if current[2] >= level:
                upper.append(current)
            if min(current[2], following[2]) < level < max(current[2], following[2]):
                # Both triangles on an edge interpolate from its lower end.
                lo, hi = sorted((current, following), key=lambda v: v[2])
                t = (level - lo[2]) / (hi[2] - lo[2])
                p = tuple(lerp(a, b, t) for a, b in zip(lo[0], hi[0]))
                n = unit(tuple(lerp(a, b, t) for a, b in zip(lo[1], hi[1])))
                cut = p, n, level
                upper.append(cut)
                lower.append(cut)
        return lower, upper

    def emit(material, vertices, normal):
        for i in range(1, len(vertices) - 1):
            points, normals, _ = zip(vertices[0], vertices[i], vertices[i + 1])
            g.tri(material, *points, normal, normals)

    for j in range(0, len(skin.indices), 3):
        ids = skin.indices[j:j + 3]
        tri = [(skin.positions[i], skin.normals[i], height[i]) for i in ids]
        a, b, c = (v[0] for v in tri)
        normal = cross(sub(b, a), sub(c, a))
        if max(v[2] for v in tri) <= -.005:
            emit("paint", tri, normal)
        elif min(v[2] for v in tri) >= .005:
            emit("accent", tri, normal)
        else:
            lower, band = split(tri, -.005)
            bead, upper = split(band, .005)
            emit("paint", lower, normal)
            emit("chrome", bead, normal)
            emit("accent", upper, normal)


def _roof(g, z, u, gap=0):
    x, y, zz = Geometry.cabin_top(g, z, u, gap)
    rise = .059 * smooth(g.header, -1.47, z) * (1 - smooth(1.55, g.backlight, z))
    return x, y + rise * (1 - u ** 4), zz


class _BusShell(Geometry):
    # The dome, its headlining and the rack feet use the same roof pressing.
    cabin_top = _roof


def _panes(g, t):
    corner = max(0, 1 - min(t - .085, .887 - t) / .12)
    flare = .072 * (1 - sqrt(max(0, 1 - corner * corner)))
    posts = [(g.cowl, lerp(-1.899, -1.709, t) + flare)]
    for z in POSTS:
        center = z + .022 * t
        posts.append((center - .030 - flare, center + .030 + flare))
    posts.append((lerp(1.920, 1.807, t) - flare, g.tailglass))
    spans = []
    for i, (left, right) in enumerate(posts):
        if i:
            last = posts[i - 1][1]
            spans.extend(((last, last + .010, "rubber"), (last + .010, left - .010, "glass"),
                          (left - .010, left, "rubber")))
        spans.append((left, right, "accent"))
    return spans


def _windows(g, side, stations, distant):
    """One skin across the six apertures, their seals and the pressed steel posts."""
    facing = (side, 0, 0)
    jamb = _window_heights(distant)

    def row(t, zs):
        # The seals under the end panes terminate on these exact jamb vertices.
        end_t = min(jamb, key=lambda v: abs(v - t))
        vertices = []
        for z in zs:
            v = end_t if z == g.cowl or z == g.tailglass else t
            n = _roof_normal(g, z, side) if v == 1 else _window_normal(g, z, v, side)
            vertices.append((z, g.cabin_side(z, v, side), n))
        return vertices

    heights = (.085, .101, .133, .205, .49, .767, .839, .870, .887) if distant else (
        .085, .101, .112, .133, .162, .205, .42, .60, .767, .810, .839, .860, .870, .887)
    lower = row(0, [z for z in body_stations(g, distant) if g.cowl <= z <= g.tailglass])
    for t in (v for v in jamb if 0 < v < .085):
        middle = row(t, stations)
        stitch_rows(g, "accent", facing, lower, middle)
        lower = middle
    previous = None
    for t in sorted(set(heights).union(v for v in jamb if .085 < v < .887)):
        strips = []
        whole = []
        for left, right, mat in _panes(g, t):
            zs = [left, *(z for z in stations if left + 1e-8 < z < right - 1e-8), right]
            vertices = row(t, zs)
            strips.append((mat, vertices))
            whole.extend(vertices[1:] if whole else vertices)
        if previous is None:
            stitch_rows(g, "accent", facing, lower, whole)
        else:
            for (_, below), (mat, above) in zip(previous, strips):
                if mat == "glass" and (t <= .101 or t > .870):
                    mat = "rubber"
                stitch_rows(g, mat, facing, below, above)
        previous = strips
    for t in (v for v in jamb if v > .887):
        upper = row(t, stations)
        stitch_rows(g, "accent", facing, whole, upper)
        whole = upper


def _windscreen_bar(g):
    rim = min(.030, (g.header - g.cowl) * .09)
    first, last = g.cowl + rim * .55, g.header - rim * .55
    stations = [first, *(z for z in _roof_stations(g, False) if first < z < last), last]
    profile = ((-.034, 0), (-.028, .004), (-.021, .006), (.021, .006), (.028, .004), (.034, 0))
    previous = None
    for z in stations:
        fade = smooth(first, first + .013, z) * (1 - smooth(last - .012, last, z))
        ring = []
        for u, depth in profile:
            p = g.cabin_top(z, u)
            n = _roof_normal(g, z, u)
            ring.append(tuple(a + b * (depth * fade + .0007) for a, b in zip(p, n)))
        if previous:
            for j, mat in enumerate(("rubber", "rubber", "accent", "rubber", "rubber")):
                g.quad(mat, previous[j], ring[j], ring[j + 1], previous[j + 1], (0, .3, -1))
        previous = ring
    for side in (-1, 1):
        def mount(u, t):
            z = lerp(g.cowl, g.header, t)
            p = g.cabin_top(z, side * u)
            n = _roof_normal(g, z, side * u)
            return tuple(a + .016 * b for a, b in zip(p, n))
        g.beam("metal", mount(.775, .065), mount(.530, .206), .008)
        g.beam("rubber", mount(.207, .252), mount(.815, .159), .009)


def _gutters(g):
    start, end = g.header + .023, g.backlight - .023
    stations = [start, *(z for z in _roof_stations(g, False) if start < z < end), end]
    section = ((0, -.012), (.009, -.009), (.013, -.004), (.010, .002), (-.004, 0))
    for side in (-1, 1):
        prev = None
        for z in stations:
            x, y, zz = g.cabin_top(z, side)
            fade = smooth(start, start + .091, z) * (1 - smooth(end - .091, end, z))
            ring = [(x + side * dx * fade, y + dy * fade, zz) for dx, dy in section]
            if prev:
                for j, mat in enumerate(("accent", "metal", "accent", "accent")):
                    dx, dy = section[j]
                    nx, ny = section[j + 1][1] - dy, dx - section[j + 1][0]
                    g.quad(mat, prev[j], ring[j], ring[j + 1], prev[j + 1], (side * nx, ny, 0))
            prev = ring


def _round_lamp(g, end, side, x, y, radius, lens):
    depth = min(.052, radius * .53)
    end_inset(g, end, side, x, y, ellipse(radius, radius, 24),
              [(.99, .99, depth * .34, "rubber"), (.93, .93, depth * .83, "chrome"),
               (.84, .84, depth * .96, "chrome"), (.805, .805, depth * .74, "dark"),
               (.71, .71, depth * 1.02, lens), (.43, .43, depth * 1.16, lens)],
              lens, base_gap=.005)
    if radius > .060:
        face = end_surface(g, end, side)
        for offset in (-.37, 0, .37):
            rx = x + radius * offset
            for a, b, da, db in ((-.50, 0, 1.06, 1.19), (0, .50, 1.19, 1.06)):
                g.beam(lens, face(rx, y + a * radius, da * depth),
                       face(rx, y + b * radius, db * depth), .0025)


def _bumper(g, end, side):
    z = g.front if end < 0 else g.rear
    front = end_surface(g, end, side)
    y = .410
    edge = g.side_point(z, y)[0]
    points = [front(edge * f, y, .064) for f in (0, .27, .57, .81, .95, 1)]
    for dz, gap in ((.027, .031), (.076, .042), (.144, .044), (.225, .036)):
        points.append(g.side_point(z - end * dz, y, side, gap))
    # Rolled ends turn back onto the corners, below the headlamps and the engine lid.
    section = [(-.024, -.049), (.009, -.054), (.027, -.039), (.033, -.011),
               (.034, .009), (.031, .031), (.013, .050), (-.024, .053),
               (-.035, .030), (-.035, -.030)]
    previous = None
    for i, (x, _, zz) in enumerate(points):
        a = points[max(0, i - 1)]
        b = points[min(len(points) - 1, i + 1)]
        dx, dz = b[0] - a[0], b[2] - a[2]
        length = hypot(dx, dz)
        nx, nz = -side * end * dz / length, side * end * dx / length
        row = [(x + nx * d, y + h, zz + nz * d) for d, h in section]
        if previous:
            for k, (depth, h) in enumerate(section):
                n = (k + 1) % len(section)
                d = depth + section[n][0]
                g.quad("rubber" if k == 3 else "accent", previous[k], row[k], row[n],
                       previous[n], (nx * d, h + section[n][1], nz * d))
        if i == len(points) - 1:
            for k in range(1, len(row) - 1):
                g.tri("accent", row[0], row[k], row[k + 1], (dx, 0, dz))
        previous = row
    g.box("metal", front(.453, .415, .023), (.064, .052, .110), .011)
    g.box("chrome", front(.453, .447, .087), (.060, .178, .052), .019)


def _ends(g):
    for side in (-1, 1):
        _round_lamp(g, -1, side, .557, .794, .112, "lamp")
        _round_lamp(g, -1, side, .566, 1.147, .040, "amber")
        _round_lamp(g, 1, side, .627, .786, .071, "brake")
        _round_lamp(g, 1, side, .628, .942, .041, "amber")
        _bumper(g, -1, side)
        _bumper(g, 1, side)
    front, back = end_surface(g, -1), end_surface(g, 1)
    for y, w in ((.964, .083), (.989, .112)):
        stripe(g, "chrome", [(-w, y + .016), (-.025, y), (.025, y), (w, y + .016)],
               .012, front, .012, (0, 0, -1))
    lid = [(-.501, .503), (.501, .503), (.531, .537), (.531, .971), (.506, 1.007),
           (.448, 1.023), (-.448, 1.023), (-.506, 1.007), (-.531, .971), (-.531, .537)]
    stripe(g, "dark", lid, .011, back, .008, (0, 0, 1), closed=True)
    g.box("chrome", back(0, .943, .018), (.110, .032, .044), .009)
    for x in (-.337, .337):
        for y in (.644, .686, .728):
            stripe(g, "dark", [(x - .101, y), (x + .101, y)], .013,
                   back, .008, (0, 0, 1))


def _saloon(g):
    # Bridge the two upholstered sections into continuous benches, with a grip
    # bolted to the back of each row for passengers using the double side door.
    for z in g.spec["seats"][1:]:
        sill = g.cabin_side(z, 0)[1]
        g.box(g.spec["trim"], (0, sill - .292, z), (.395, .077, .393), .032)
        rows = [(sill - .309, z + .147, .066), (sill + .062, z + .194, .059),
                (sill + .175, z + .222, .052), (sill + .202, z + .238, .037)]
        previous = None
        for y, center, half in rows:
            row = [(x, y, center + d) for x, d in
                   ((-.245, -half), (.245, -half), (.245, half), (-.245, half))]
            if previous:
                for j, outward in enumerate(((0, 0, -1), (1, 0, 0), (0, 0, 1), (-1, 0, 0))):
                    k = (j + 1) % 4
                    g.quad(g.spec["trim"], previous[j], row[j], row[k], previous[k], outward)
            previous = row
        g.quad(g.spec["trim"], *previous, (0, 1, 0))
        for side in (-1, 1):
            g.beam("metal", (side * .546, sill + .130, z + .259),
                   (side * .546, sill + .156, z + .324), .011)
        g.beam("chrome", (-.546, sill + .156, z + .324), (.546, sill + .156, z + .324), .011)

    side = side_surface(g, 1)
    for z, foot in ((-.458, .320), (.113, .334)):
        stripe(g, "dark", [(z, foot), (z, .990), (z, 1.14), (z, 1.26)], .006,
               side, .0038, (1, 0, 0))
    # Continue the cab door shutline around the aft quadrant of the front wheel.
    axle = g.spec["axles"][0]
    seam_radius = g.arch + .032
    door_corner = g.spec["doors"][-1] - .037
    start_angle = acos((door_corner - axle) / seam_radius)
    threshold = [(axle + seam_radius * cos(t), g.spec["radius"] + seam_radius * sin(t))
                 for t in samples(start_angle, 0., .075)]
    threshold.extend(((-.790, .320), (.072, .320), (.113, .334)))
    stripe(g, "dark", threshold, .006, side, .0038, (1, 0, 0))
    for z in (-.539, -.381):
        g.beam("chrome", side(z - .036, 1.019, .025), side(z + .035, 1.023, .025), .010)
        g.cylinder("metal", side(z, 1.020, .003), side(z, 1.020, .026), .015, 10)
    for z in (-1.014, .137):
        for y in (.762, 1.044):
            g.cylinder("metal", side(z, y - .025, .009), side(z, y + .025, .009), .015, 10)
    g.box("rubber", (.860, .288, -.353), (.143, .037, .913), .013)
    g.box("metal", (.918, .307, -.353), (.014, .008, .875), .003)


def _engine_vents(g, side):
    face = side_surface(g, side)
    for i in range(9):
        z = 1.388 + .055 * i
        low = .884 + .017 * ((i - 4) / 4) ** 2
        outline = [(z - .011, low), (z + .013, low + .008), (z + .040, 1.052),
                   (z + .032, 1.065), (z + .009, 1.058), (z - .016, low + .014)]
        patch(g, "dark", outline, face, .006, (side, 0, 0))
        a, b, c, d = (face(z - .017, low + .012, .004), face(z - .003, low + .014, .024),
                      face(z + .027, 1.055, .024), face(z + .007, 1.060, .004))
        g.quad("paint", a, b, c, d, (side, 0, 0))
        g.quad("metal", b, face(z + .002, low + .018, .013),
               face(z + .032, 1.052, .013), c, (side, 0, 1))


def _rack(g):
    z0, z1 = -.012, 1.355
    bed = max(_roof(g, z, 0)[1] for z in (z0, .62, z1)) + .040
    for z in (z0 + .073, z1 - .073):
        for side in (-1, 1):
            foot = _roof(g, z, side * .807)
            x, y, zz = foot
            g.box("rubber", (x, y + .004, zz), (.066, .017, .103), .005)
            g.beam("metal", (x, y + .010, zz), (side * .606, bed, z), .014)
        g.beam("metal", (-.621, bed, z), (.621, bed, z), .014)
    for i, x in enumerate((-.482, -.322, -.161, 0, .161, .322, .482)):
        g.box(("#aa754d", "#be8b59")[i % 2], (x, bed + .020, (z0 + z1) * .5),
              (.077, .022, z1 - z0), .007)
    for side in (-1, 1):
        for z, turn in ((z0, 1), (z1, -1)):
            g.beam("metal", (side * .606, bed, z + turn * .073),
                   (side * .606, bed + .068, z + turn * .025), .011)
            g.beam("metal", (side * .606, bed + .068, z + turn * .025),
                   (side * .581, bed + .068, z), .010)
        g.beam("metal", (side * .606, bed + .068, z0 + .025),
               (side * .606, bed + .068, z1 - .025), .010)
    for z in (z0, z1):
        g.beam("metal", (-.581, bed + .068, z), (.581, bed + .068, z), .010)


def detail(g):
    _windscreen_bar(g)
    _gutters(g)
    _ends(g)
    _saloon(g)
    for side in (-1, 1):
        _engine_vents(g, side)
    _rack(g)


def coach(g, distant=False):
    shell = _BusShell(g.spec, g.flank)
    shell.parts = g.parts
    stations = _roof_stations(shell, distant)
    build_deck(shell, distant)
    canopy_top(shell, stations, distant)
    shell.parts["accent"] = shell.parts.pop("paint")
    for side in (-1, 1):
        _windows(shell, side, stations, distant)
    build_fenders(shell, distant)
    build_ends(shell, distant)
    _two_tone(shell)
    if distant:
        from bake import distant_detail
        build_fittings(shell, g.spec, distant=True)
        fittings = Geometry(g.spec, g.flank)
        detail(fittings)
        distant_detail(shell, fittings)
    else:
        build_fittings(shell, g.spec)
