"""Clifftop 4×4, a short coast-road utility with a bolt-on glassfibre hardtop."""
from math import asin, copysign, cos, exp, hypot, pi, sin, sqrt, tau

from coachwork import deck_surface, end_inset, end_surface, patch, side_surface, stripe
from geometry import (Profile, add, cross, divisions, lerp, mul, oriented_normal,
                      parametric, samples, smooth, sub, unit)


SPEC = dict(
    external_fenders=True,
    id="clifftop_4x4", name="Clifftop 4×4", category="suv",
    length=3.77, width=1.87, height=1.86, radius=.399, tire=.258,
    axles=(-1.113, 1.005), track=1.543, clearance=.383, arch_radius=.464,
    paint="#71764b", accent="#e6dbbd", trim="#927b59",
    rim=(6, .515, "steel"), rim_color="#c5beaa", arch_material="rubber",
    seats=(.105, .935), doors=(-.514, .519), pillars=(.519,),
    windshield_end=-.478, rear_glass_start=1.437, side_glass_end=1.359,
    front_plate_y=.688, rear_plate_y=.687, plate_text="CLF274",
    body=[
        (-1.782, .721, .977, 1.015), (-1.694, .758, 1.001, 1.052),
        (-1.485, .779, 1.007, 1.089), (-1.113, .785, 1.024, 1.118),
        (-.760, .797, 1.055, 1.145), (-.645, .807, 1.111, 1.150),
        (-.539, .825, 1.138, 1.159), (.470, .820, 1.126, 1.149),
        (.681, .831, 1.135, 1.152), (1.005, .837, 1.138, 1.156),
        (1.390, .827, 1.132, 1.151), (1.557, .797, 1.108, 1.137),
    ],
    cabin=[
        (-.649, 1.114, 1.150, .751, .741), (-.608, 1.126, 1.302, .754, .735),
        (-.546, 1.136, 1.542, .759, .725), (-.478, 1.139, 1.796, .763, .712),
        (-.407, 1.139, 1.825, .765, .708), (-.245, 1.137, 1.832, .767, .707),
        (.534, 1.129, 1.837, .771, .714), (1.312, 1.135, 1.832, .772, .710),
        (1.437, 1.132, 1.813, .766, .709), (1.466, 1.127, 1.639, .763, .722),
        (1.502, 1.120, 1.385, .757, .733), (1.538, 1.114, 1.138, .748, .738),
    ],
)


def flank(z, t):
    door = smooth(-.65, -.49, z) * (1 - smooth(.46, .63, z))
    return .014 * exp(-((t - .73) / .12) ** 2) - door * .024 * exp(-((t - .46) / .19) ** 2)


def _clipped(w, h, cut):
    return [(-w + cut, -h), (w - cut, -h), (w, -h + cut), (w, h - cut),
            (w - cut, h), (-w + cut, h), (-w, h - cut), (-w, -h + cut)]


def _hardtop(g):
    start, end = g.header, g.backlight
    zs = divisions([start, -.37, -.11, .65, 1.10, 1.33, end, *(
        z for z in g.cabin.z if start < z < end)], .18)
    us = [-1, -.92, -.74, -.51, -.466, -.42, -.375, 0,
          .375, .42, .466, .51, .74, .92, 1]

    def cap(z, u):
        run = smooth(-.37, -.11, z) * (1 - smooth(1.10, 1.33, z))
        bead = smooth(.375, .42, abs(u)) * (1 - smooth(.466, .51, abs(u)))
        return g.cabin_top(z, u, .011 + .012 * run * bead)

    parametric(g, "accent", zs, us, cap, (0, 1, 0))
    for z, facing in ((start, -1), (end, 1)):
        for u, v in zip(us, us[1:]):
            g.quad("accent", cap(z, u), cap(z, v), g.cabin_top(z, v, -.008),
                   g.cabin_top(z, u, -.008), (0, .1, facing))

    # The roof edge turns down over a rubber bead. The side shell behind the
    # doors has an actual opening onto the shared glass, with radiused corners.
    for side in (-1, 1):
        outward = (side, 0, 0)
        last = None
        for z in zs:
            x, y, zz = cap(z, side)
            row = [(x + side * dx, y + dy, zz) for dx, dy in
                   ((0, 0), (.020, -.002), (.028, -.010), (.028, -.038),
                    (.024, -.046), (.009, -.047), (.004, -.038))]
            if last:
                for j, mat in enumerate(("accent", "accent", "accent", "accent", "rubber", "rubber")):
                    g.quad(mat, last[j], row[j], row[j + 1], last[j + 1],
                           (side if j else 0, 1 if j < 2 else (-.4 if j >= 4 else 0), 0))
            last = row

        def wall(z, t, gap):
            return g.cabin_side(z, t, side, gap)

        front, back = .510, 1.340
        outer = [(front, 0), (back, 0), (back, 0), (back, 1),
                 (back, 1), (front, 1), (front, 1), (front, 0)]
        opening = [(.645, .155), (1.242, .155), (1.286, .222), (1.286, .753),
                   (1.235, .826), (.649, .826), (.600, .754), (.600, .224)]
        for i in range(len(opening)):
            j = (i + 1) % len(opening)
            patch(g, "accent", [outer[i], outer[j], opening[j], opening[i]],
                  wall, .011, outward, max_step=.16)
        stripe(g, "rubber", opening, .029, wall, .016, outward, max_step=.095, closed=True)
        parametric(g, "accent", [back, 1.392, 1.437, 1.466, 1.502, g.tailglass],
                   [0, .23, .53, .78, 1], lambda z, t: wall(z, t, .011), outward)
        stripe(g, "dark", [(front, .020), (1.334, .020), (1.468, .020)],
               .019, wall, .015, outward)


def _tangent(points, i, loop=False):
    if not loop and i == 0:
        return sub(points[1], points[0])
    if not loop and i == len(points) - 1:
        return sub(points[-1], points[-2])
    return add(unit(sub(points[i], points[i - 1])),
               unit(sub(points[(i + 1) % len(points)], points[i])))


def _sweep(g, rows, materials, sign=1, loop=False, first_normals=None):
    """Keep the normals continuous along and across a formed sheet's section."""
    columns = list(zip(*rows))
    normals = []
    for i, row in enumerate(rows):
        ns = [mul(unit(cross(_tangent(col, i, loop), _tangent(row, j))), sign)
              for j, col in enumerate(columns)]
        if first_normals is not None:
            ns[0] = first_normals[i]
        normals.append(ns)
    for i in range(len(rows) if loop else len(rows) - 1):
        k = (i + 1) % len(rows)
        for j, material in enumerate(materials):
            ids = ((i, j), (k, j), (k, j + 1), (i, j + 1))
            ns = tuple(normals[a][b] for a, b in ids)
            g.quad(material, *(rows[a][b] for a, b in ids), add(ns[0], ns[2]), ns)


def _fender(g, axle, side):
    arch, r = g.arch, SPEC["radius"]
    start, end = -.600, min(.572, g.rear - axle - .018)
    # A small tangent fillet joins the circular opening to the horizontal hem.
    # Offset the binding radially so it keeps its width beside a vertical tyre.
    toe = .032
    tangent = asin(toe / (arch + toe))
    center = sqrt((arch + toe) ** 2 - toe ** 2)
    toe_arc = [(center - toe * sin(a), r + toe * (1 - cos(a)), sin(a), cos(a))
               for a in samples(0, pi / 2 - tangent, .20)[:-1]]
    cut = ([(d, r, 0, 1) for d in samples(start, -center, .028)[:-1]] +
           [(-d, y, -nz, ny) for d, y, nz, ny in toe_arc] +
           [(-arch * cos(a), r + arch * sin(a), -cos(a), sin(a))
            for a in samples(tangent, pi - tangent, pi / 36)] +
           list(reversed(toe_arc)) + [(d, r, 0, 1) for d in samples(center, end, .025)[1:]])
    rows = []
    for d, low, nz, ny in cut:
        offset = d + .018 * nz
        lead = smooth(start, -.349, offset)
        tail = 1 - smooth(.324, end, offset)
        top = .574 + (.402 if axle < 0 else .415) * lead * tail
        wing = smooth(start, -.440, offset) * (1 - smooth(.402, end, offset))

        # Both ends disappear into the parent panel. The root follows the skin
        # at each height, including the swept corners and the inner arch lip.
        def point(y, fraction, inset=0, radial=.018):
            z = axle + d + radial * nz
            x, _, contact_z = g.side_point(z, y, side)
            root = abs(x) - .035
            edge = lerp(abs(x) - .012, .933, wing)
            # The outer stamping follows the wheel. The root meets the body's
            # changing longitudinal sweep through the height of the shoulder.
            arch_z = g.side_point(z, r + .02, side)[2]
            depth = lerp(contact_z, arch_z, wing * fraction)
            return side * (lerp(root, edge, fraction) - inset), y, depth

        top_span = abs(point(top, 1)[0] - point(top, 0)[0])
        low_span = abs(point(low, 1)[0] - point(low, 0)[0])
        brow, hem = min(.034, top_span * .37), min(.013, low_span * .35)
        # Shelf, rolled shoulder, pressed face, rubber binding and underside.
        row = [point(top + .009 * wing * (1 - t) ** 2, t, brow * t)
               for t in (0, .35, .72, 1)]
        for a in range(1, 7):
            angle = pi * a / 12
            row.append(point(top - .030 * (1 - cos(angle)), 1, brow * (1 - sin(angle))))
        for t in (.26, .55, .82, 1):
            y = lerp(top - .030, low + .018 * ny, t)
            row.append(point(y, 1, -.0015 * wing * sin(pi * t) ** 2))
        binding_start = len(row) - 1
        for a in range(1, 6):
            angle = pi * a / 10
            radial = .018 * (1 - sin(angle))
            row.append(point(low + radial * ny, 1, hem * (1 - cos(angle)), radial))
        for t in (.5, 0):
            radial = .010 * (1 - t) ** 2
            row.append(point(low + radial * ny, t, hem * t, radial))
        rows.append(row)
    materials = ["paint"] * binding_start + ["rubber"] * (len(rows[0]) - 1 - binding_start)
    _sweep(g, rows, materials, side)


_LID = Profile([(-1.773, .500, .025), (-1.694, .524, .045), (-1.485, .533, .060),
                (-1.110, .550, .056), (-.830, .579, .039), (-.736, .587, .022)])


def _lid_height(z, x):
    width, rise = _LID(z)
    q = (x / width) ** 2
    return rise * (1 - .15 * q - .09 * q * q)


def _bonnet(g):
    front, back = _LID.z[0], _LID.z[-1]
    nose_radius, tail_radius, roll = .062, .050, .020
    middle = divisions([front + nose_radius, back - tail_radius, *(
        z for z in g.body.z + _LID.z if front + nose_radius < z < back - tail_radius)], .081)
    across = samples(-1, 1, .11)

    def rails(inset):
        rows = []
        for end, radius, direction in ((front, nose_radius, -1), (back, tail_radius, 1)):
            arc = []
            for i in range(6):
                angle = pi * i / 12
                z = end - direction * radius + direction * (radius - inset) * cos(angle)
                w = _LID(z)[0] - inset - (radius - inset) * (1 - sin(angle))
                arc.append((z, w))
            if direction < 0:
                rows.extend(arc)
                rows.extend((z, _LID(z)[0] - inset) for z in middle)
            else:
                rows.extend(reversed(arc))
        return rows

    def perimeter(stations):
        f, fw = stations[0]
        b, bw = stations[-1]
        return ([(f, u * fw) for u in across] + [(z, w) for z, w in stations[1:-1]] +
                [(b, u * bw) for u in reversed(across)] + [(z, -w) for z, w in stations[-2:0:-1]])

    def crown(z, x):
        return g.deck_point(z, x, _lid_height(z, x))

    def top_normal(z, x):
        e = .0005
        return oriented_normal(sub(crown(z + e, x), crown(z - e, x)),
                               sub(crown(z, x + e), crown(z, x - e)), (0, 1, 0))

    # Cartesian derivatives keep the highlights continuous across the crown
    # and at the four rounded corners where the boundary grid changes direction.
    inner = rails(roll)
    grid = [[(crown(z, u * w), top_normal(z, u * w)) for u in across] for z, w in inner]
    g.sheet("paint", grid, (0, 1, 0))
    top_normals = [top_normal(z, x) for z, x in perimeter(inner)]
    rings = []
    for i in range(7):
        angle = pi * i / 12
        ring = []
        for z, x in perimeter(rails(roll * (1 - sin(angle)))):
            h = _lid_height(z, x)
            ring.append(g.deck_point(z, x, h - min(.015, h * .53) * (1 - cos(angle))))
        rings.append(ring)
    # The painted skirt meets a narrow dark gasket. Its outer return is sunk
    # into the fixed apron along all four edges, including under the catches.
    for inset, gap in ((0, .0045), (-.003, .0035), (-.0055, -.008)):
        rings.append([g.deck_point(z, x, gap) for z, x in perimeter(rails(inset))])
    _sweep(g, list(zip(*rings)), ["paint"] * 7 + ["rubber"] * 2, loop=True,
           first_normals=top_normals)
    for side in (-1, 1):
        skin = deck_surface(g, side)
        # A flush cowl vent and an over-centre hook hold each side of the bonnet.
        vent = [(-.725, .132), (-.675, .138), (-.680, .532), (-.729, .540)]
        patch(g, "dark", vent, skin, .005, (0, 1, 0))
        for x in (.189, .277, .365, .453):
            stripe(g, "paint", [(-.724, x), (-.679, x + .014)], .013,
                   skin, .011, (0, 1, 0))
        z = -1.040
        edge = _LID(z)[0]
        pivot, catch = edge + .065, edge - .027
        foot = [(z + dz, pivot + dx) for dz, dx in _clipped(.041, .023, .009)]
        patch(g, "metal", foot, skin, .003, (0, 1, 0), max_step=.035)
        a = skin(z, pivot, .009)
        b = skin(z, edge + .013, _lid_height(z, catch) + .009)
        c = skin(z, catch, _lid_height(z, catch) + .006)
        g.cylinder("dark", skin(z - .018, pivot, .008), skin(z + .018, pivot, .008), .008, 12)
        g.cylinder("rubber", a, b, .014, 12)
        g.beam("metal", b, c, .007)
        g.cylinder("metal", skin(z - .016, catch, _lid_height(z - .016, catch) + .003),
                   skin(z + .016, catch, _lid_height(z + .016, catch) + .003), .007, 12)


def _bumper(g, end):
    half_width, channel_depth = .897, .138
    wrap = .019 if end > 0 else .061

    def face_z(x):
        return g.end_point(end, x, .53, .113 - wrap * smooth(.52, .9, abs(x)))[2]

    stations = [-half_width, -.847, -.690, -.438, 0, .438, .690, .847, half_width]
    if end > 0:
        stations = divisions([*stations, -.65, -.52, .52, .65], .055)
    tail_half_width = g.body(g.rear)[0]
    rowset = []
    for x in stations:
        tuck = smooth(.52, .9, abs(x))
        low, high = .415 + .070 * tuck, .590 + .028 * tuck
        inner_x = x
        if end > 0:
            # The wheel-facing flange turns into the tail panel. The exposed
            # face retains the full bumper width and the end plate stays planar.
            inset = (half_width - tail_half_width) * smooth(.65, half_width, abs(x))
            inner_x -= copysign(inset, x)
        outer_z, inner_z = face_z(x), face_z(inner_x) - end * channel_depth
        row = []
        for y, depth in ((low + .022, .131), (low, .085), (low, .022), (low + .021, 0),
                         (high - .016, 0), (high, .019), (high, .119), (high - .024, channel_depth)):
            t = depth / channel_depth
            row.append((lerp(x, inner_x, t), y, lerp(outer_z, inner_z, t)))
        rowset.append(row)
    section = [("dark", (0, -1, -end)), ("dark", (0, -1, 0)), ("dark", (0, -.5, end)),
               ("#484b45", (0, 0, end)), ("#5c5f55", (0, .5, end)), ("#5c5f55", (0, 1, 0)),
               ("dark", (0, .4, -end)), ("dark", (0, 0, -end))]
    for i, (mat, normal) in enumerate(section):
        j = (i + 1) % len(section)
        if end < 0:
            for a, b in zip(rowset, rowset[1:]):
                g.quad(mat, a[i], b[i], b[j], a[j], normal)
            continue
        # Smooth along the rear sweep while retaining the folded channel edges.
        rail = [row[i] for row in rowset]
        next_rail = [row[j] for row in rowset]
        strip = []
        for k, (a, b) in enumerate(zip(rail, next_rail)):
            across = sub(b, a)
            strip.append([(a, oriented_normal(_tangent(rail, k), across, normal)),
                          (b, oriented_normal(_tangent(next_rail, k), across, normal))])
        g.sheet(mat, strip, normal)
    for row, side in ((rowset[0], -1), (rowset[-1], 1)):
        for i in range(1, len(row) - 1):
            g.tri("dark", row[0], row[i], row[i + 1], (side, 0, 0))
    for side in (-1, 1):
        x = side * .457
        _, _, z = g.end_point(end, x, .53, .110)
        g.box("dark", (x, .509, z), (.086, .090, .041), .008)
        # Bent recovery eye has a clear opening and two feet welded to the face.
        path = [(-.024, .509, .012), (-.028, .478, .042), (-.021, .447, .047),
                (.021, .447, .047), (.028, .478, .042), (.024, .509, .012)]
        for a, b in zip(path, path[1:]):
            g.cylinder("#ab8662", (x + a[0], a[1], z + end * a[2]),
                       (x + b[0], b[1], z + end * b[2]), .011, 8)


def _headlamp(g, side):
    face = end_surface(g, -1, side)
    cx, cy, rx, ry = .548, .878, .112, .104
    # Section from the crown of the sealed lens through the spun retaining ring
    # to the gasket. The outer edge stays below the fixed apron beside the lid.
    rings = [(0, .036, None), (.28, .035, "lamp"), (.52, .030, "lamp"),
             (.65, .025, "lamp"), (.720, .019, "lamp"), (.747, .018, "#acb6af"),
             (.764, .019, "dark"), (.788, .025, "dark"), (.816, .029, "metal"),
             (.845, .028, "metal"), (.867, .024, "metal"), (.900, .023, "paint"),
             (.940, .020, "paint"), (.976, .013, "paint"), (.993, .007, "paint"),
             (1.011, .004, "rubber"), (1.026, -.006, "rubber")]
    depth = Profile([(r, gap) for r, gap, _ in rings])

    def skin(x, y, gap=0):
        radius = hypot((x - cx) / rx, (y - cy) / ry)
        return face(x, y, depth(radius)[0] + gap)

    rows = []
    for r, _, _ in rings:
        row = []
        for i in range(40):
            a = tau * i / 40
            x, y = cx + rx * r * cos(a), cy + ry * r * sin(a)
            e = .00015
            n = oriented_normal(sub(skin(x + e, y), skin(x - e, y)),
                                sub(skin(x, y + e), skin(x, y - e)), (0, 0, -1))
            row.append((skin(x, y), n))
        rows.append(row + row[:1])
    for i, (_, _, mat) in enumerate(rings[1:]):
        g.sheet(mat, rows[i:i + 2], (0, 0, -1))
    for offset in (-.034, 0, .034):
        rise = .045 if offset else .051
        stripe(g, "#c1cec8", [(cx + offset, cy - rise), (cx + offset, cy + rise)],
               .005, skin, .0011, (0, 0, -1), max_step=.014)


def _nose(g):
    face, forward = end_surface(g, -1), (0, 0, -1)
    grille = [(-.348, -.066), (-.308, -.107), (.308, -.107), (.348, -.066),
              (.364, .070), (.332, .103), (-.332, .103), (-.364, .070)]
    end_inset(g, -1, 1, 0, .877, grille,
              [(.991, .970, .015, "dark"), (.965, .88, .024, "metal"),
               (.935, .78, .010, "dark")], "rubber", max_step=.14)
    for dy in (-.051, -.017, .017, .051):
        half = .305 + .060 * dy
        stripe(g, "#757b6e", [(-half, .877 + dy), (0, .877 + dy), (half, .877 + dy)],
               .012, face, .023, forward)
    for side in (-1, 1):
        _headlamp(g, side)
        end_inset(g, -1, side, .550, .745, _clipped(.080, .024, .009),
                  [(.97, .94, .016, "dark"), (.90, .78, .025, "metal"),
                   (.84, .68, .029, "amber")], "amber")
    crest = [(-.054, .928), (0, .951), (.054, .928), (.049, .890), (0, .871), (-.049, .890)]
    patch(g, "metal", crest, face, .030, forward)
    patch(g, "paint", [(x * .85, .910 + (y - .910) * .81) for x, y in crest], face, .033, forward)
    stripe(g, "accent", [(-.030, .903), (-.005, .925), (.013, .913), (.029, .921)],
           .007, face, .036, forward)


def _door(g, side):
    wall, outward = side_surface(g, side), (side, 0, 0)
    z = SPEC["doors"][0]
    for y in (.668, .969):
        leaves = [[(-.069, -.023), (-.018, -.032), (.001, -.018), (.001, .020), (-.069, .026)],
                  [(.006, -.018), (.038, -.027), (.106, -.015), (.106, .012), (.034, .031), (.006, .020)]]
        for leaf in leaves:
            shape = [(z + u, y + v) for u, v in leaf]
            patch(g, "dark", shape, wall, .011, outward)
            patch(g, "#999782", [(z + u * .94, y + v * .83) for u, v in leaf], wall, .016, outward)
        pin = z + .004
        g.cylinder("metal", wall(pin, y - .047, .020), wall(pin, y + .047, .020), .014, 10)
        for u in (-.049, .083):
            g.cylinder("dark", wall(z + u, y, .014), wall(z + u, y, .019), .008, 6)
    # Bent tubular sill guard, with a perforated tread at the centre of the door.
    for z in (-.356, .355):
        g.beam("dark", wall(z, .431, -.015), (side * .874, .403, z), .019)
    g.box("dark", (side * .865, .422, .017), (.121, .039, .822), .012)
    g.beam("dark", (side * .915, .417, -.383), (side * .915, .417, .422), .018)
    for z in (-.270, -.135, 0, .135, .270):
        g.box("#737467", (side * .863, .444, z), (.080, .006, .038), .002)


def _spare(g):
    # The spare has a shallow pressed rim seen through six scalloped vents,
    # and two staggered rows of lugs carried around both tread shoulders.
    cx, cy, base_z = .077, 1.162, 1.598

    def wheel(r, theta, depth):
        return cx + r * cos(theta), cy + r * sin(theta), base_z + depth

    def bands(profile, mat):
        for (r0, z0), (r1, z1) in zip(profile, profile[1:]):
            for i in range(36):
                a, b = tau * i / 36, tau * (i + 1) / 36
                normal = ((z1 - z0) * cos(a), (z1 - z0) * sin(a), r0 - r1)
                g.quad(mat, wheel(r0, a, z0), wheel(r0, b, z0),
                       wheel(r1, b, z1), wheel(r1, a, z1), normal)

    for x in (-.125, .266):
        g.beam("dark", (x, .991, 1.530), (cx, cy, base_z + .078), .032)
        g.beam("dark", (x, 1.104, 1.513), (cx, cy, base_z + .078), .027)
    bands([(.200, .016), (.312, .012), (.367, .029), (.390, .050),
           (.397, .071), (.397, .182), (.389, .203), (.366, .224),
           (.305, .243), (.243, .249), (.201, .244)], "rubber")
    for row in range(2):
        for i in range(24):
            angle = tau * (i + .43 * row) / 24
            start = .056 + .067 * row
            sweep = .036 if row else -.036
            outline = [(-.066, start), (.055, start), (.055 + sweep, start + .064),
                       (-.066 + sweep, start + .064)]
            top = [wheel(.404, angle + a, z) for a, z in outline]
            foot = [wheel(.392, angle + a, z) for a, z in outline]
            g.quad("rubber", *top, (cos(angle), sin(angle), 0))
            for j, normal in enumerate(((0, 0, -1), (-sin(angle), cos(angle), 0),
                                        (0, 0, 1), (sin(angle), -cos(angle), 0))):
                k = (j + 1) % 4
                g.quad("rubber", top[j], top[k], foot[k], foot[j], normal)
    rim = SPEC["rim_color"]
    bands([(.206, .243), (.202, .252), (.193, .253), (.183, .225), (.174, .221)], rim)
    bands([(.202, .110), (.202, .239)], "dark")
    g.cylinder("dark", (cx, cy, base_z + .106), (cx, cy, base_z + .123), .202, 30)
    for i in range(6):
        ring = []
        for f, inner, outer in ((-.50, .141, .141), (-.28, .141, .141), (-.18, .120, .159),
                                (0, .115, .163), (.18, .120, .159), (.28, .141, .141), (.50, .141, .141)):
            a = tau * (i + f) / 6
            ring.append([wheel(.071, a, .249), wheel(inner, a, .222), wheel(outer, a, .218),
                         wheel(.174, a, .221)])
        for j, (a, b) in enumerate(zip(ring, ring[1:])):
            for k in (0, 2):
                g.quad(rim, a[k], b[k], b[k + 1], a[k + 1], (0, 0, 1))
            if j in (0, 5):
                g.quad(rim, a[1], b[1], b[2], a[2], (0, 0, 1))
        a = tau * i / 6
        g.cylinder("metal", wheel(.082, a, .238), wheel(.082, a, .253), .009, 6)
    g.cylinder(rim, (cx, cy, base_z + .229), (cx, cy, base_z + .249), .073, 24)
    g.cylinder("dark", (cx, cy, base_z + .249), (cx, cy, base_z + .264), .040, 12)


def _tail(g):
    face = end_surface(g, 1)
    gate = [(-.618, 1.104), (-.620, .782), (-.597, .652), (-.563, .623),
            (.560, .623), (.616, .666), (.618, 1.102)]
    stripe(g, "dark", gate, .011, face, .007, (0, 0, 1))
    for y in (.767, 1.047):
        for x in (.565, .642):
            cx, cy, z = face(x, y, .012)
            g.box("#888776", (cx, cy, z), (.080, .048, .021), .005)
        g.cylinder("metal", face(.601, y - .040, .023), face(.601, y + .040, .023), .012, 10)
    cx, cy, z = face(-.498, 1.019, .025)
    g.box("dark", (cx, cy, z), (.106, .047, .027), .008)
    g.beam("metal", face(-.541, 1.030, .039), face(-.455, 1.030, .039), .008)
    for side in (-1, 1):
        end_inset(g, 1, side, .706, .906, _clipped(.065, .132, .016),
                  [(.975, .98, .020, "rubber"), (.875, .943, .033, "metal"),
                   (.825, .909, .034, "dark")], "dark")
        for cy, h, mat in ((.965, .047, "brake"), (.891, .019, "amber"), (.831, .029, "reverse_lens")):
            end_inset(g, 1, side, .706, cy, _clipped(.047, h, .006),
                      [(.975, .970, .037, "dark"), (.916, .867, .047, mat)],
                      mat, base_gap=.034)
    _spare(g)


def detail(g):
    _hardtop(g)
    _bonnet(g)
    _nose(g)
    for side in (-1, 1):
        for axle in SPEC["axles"]:
            _fender(g, axle, side)
        _door(g, side)
    _tail(g)
    for end in (-1, 1):
        _bumper(g, end)
