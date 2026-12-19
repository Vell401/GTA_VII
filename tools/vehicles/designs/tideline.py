"""Tideline Dropside. Forward-control builder's lorry with split timber dropsides."""
from copy import copy
from math import cos, hypot, pi, sin

from coachwork import ellipse, end_inset, end_surface, patch, side_surface, stripe
from fittings import _plate, mirror_stay
from geometry import _glass_bands, _roof_stations, lerp, samples, smooth


SPEC = dict(
    id="tideline", name="Tideline Dropside", category="utility",
    length=6.00, width=2.10, height=2.35, radius=.372, tire=.218,
    axles=(-1.984, 1.572), track=1.740, clearance=.329, arch_radius=.430,
    rim=(7, .647, "steel"), rim_color="#acada3", arch_material="dark",
    paint="#a74e39", accent="#e6d9ba", trim="#627271", roof_material="accent",
    seats=(-1.813,), doors=(-2.712, -1.337), pillars=(), side_glass_end=-1.433,
    windshield_end=-2.537, rear_glass_start=-1.295,
    plates=False, plate_text="TDL352",
    # The commercial chassis carries two independent bodies. The sheet metal
    # stops at the back of the tilting cab, including its floor and rear wall.
    body=[
        (-2.941, .906, 1.359, 1.393), (-2.881, .946, 1.431, 1.455),
        (-2.764, .979, 1.458, 1.494), (-2.485, .998, 1.449, 1.488),
        (-1.984, 1.005, 1.403, 1.466), (-1.609, .996, 1.381, 1.435),
        (-1.332, .990, 1.398, 1.444), (-1.177, .974, 1.408, 1.445),
        (-1.085, .943, 1.386, 1.421),
    ],
    cabin=[
        (-2.817, 1.454, 1.480, .909, .901), (-2.756, 1.460, 1.657, .934, .913),
        (-2.652, 1.457, 2.006, .949, .894), (-2.537, 1.448, 2.269, .950, .880),
        (-2.432, 1.437, 2.316, .949, .881), (-2.043, 1.405, 2.337, .953, .882),
        (-1.601, 1.390, 2.336, .953, .882), (-1.295, 1.404, 2.306, .943, .881),
        (-1.247, 1.406, 2.206, .938, .882), (-1.188, 1.410, 1.736, .928, .891),
        (-1.151, 1.411, 1.442, .916, .907),
    ],
)

X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
BED_FRONT, BED_MID, BED_REAR = -.907, .987, 2.881
BOARD_HEIGHTS = (1.098, 1.247, 1.396)
CHANNEL, IRON, GALV = "#364343", "#506260", "#9daba6"
# Sawn face, latewood, worn bevel and cut end.
TIMBER = (
    ("#a98159", "#916c4b", "#bb966e", "#8c674a"),
    ("#b08a63", "#987654", "#c39d78", "#967455"),
    ("#9f7753", "#896447", "#b58b65", "#886548"),
    ("#b28b60", "#9c7752", "#c29c72", "#967151"),
)


def _plank(g, center, along, across, face, length, width, thickness, seed, two_faces=False):
    """Eight-sided sawn section with a few tapered latewood bands on the broad face."""
    wood, grain, edge, end = TIMBER[seed % len(TIMBER)]
    half, wide, deep = length / 2, width / 2, thickness / 2
    corner = min(.005, deep * .24)
    section = [(-wide, deep-corner), (-wide+corner, deep), (wide-corner, deep),
               (wide, deep-corner), (wide, -deep+corner), (wide-corner, -deep),
               (-wide+corner, -deep), (-wide, -deep+corner)]

    def point(u, v, n):
        return tuple(c + u*a + v*b + n*f for c, a, b, f in zip(center, along, across, face))

    ends = [[point(u, v, n) for v, n in section] for u in (-half, half)]
    for i, (v, n) in enumerate(section):
        j = (i + 1) % len(section)
        next_v, next_n = section[j]
        outward = tuple(a*(v+next_v)/wide + b*(n+next_n)/deep for a, b in zip(across, face))
        mat = edge if i in (0, 2, 4, 6) else wood
        g.quad(mat, ends[0][i], ends[1][i], ends[1][j], ends[0][j], outward)
        for sign, ring in zip((-1, 1), ends):
            g.tri(end, point(sign*half, 0, 0), ring[i], ring[j],
                  tuple(sign*c for c in along))

    for sign in ((-1, 1) if two_faces else (1,)):
        for lane in range(2):
            phase = seed * 1.73 + lane * 3.21 + sign * .43
            start = half * ((-.73 if lane == 0 else .03) + .136*sin(phase))
            span = length * (.245 + .095*sin(phase + .89))
            level = wide * (.38*sin(phase + 2.1))
            last = None
            for f, crown in ((0, 0), (.19, .56), (.48, 1), (.77, .70), (1, 0)):
                v = level + wide * .075*sin(phase + f*3.5)
                w = wide * (.039 + .017*sin(phase)) * crown
                row = [point(start + f*span, v+s*w, sign*(deep+.00065)) for s in (-1, 1)]
                if last:
                    g.quad(grain, *last, row[1], row[0], tuple(sign*c for c in face))
                last = row


def _bed_boards(g):
    start, finish = BED_FRONT-.013, BED_REAR+.013
    for i in range(10):
        x = (i-4.5) * .192
        _plank(g, (x, .998, (start+finish)/2), Z, X, Y,
               finish-start, .188, .056, (1, 2, 0, 1, 3, 0, 2, 3, 1, 0)[i] + 4*i)
    for side in (-1, 1):
        face = (side, 0, 0)
        for leaf, (a, b) in enumerate(zip((BED_FRONT, BED_MID), (BED_MID, BED_REAR))):
            for row, y in enumerate(BOARD_HEIGHTS):
                seed = 7 + row*3 + leaf*9 + side
                _plank(g, (side*.974, y, (a+b)/2), Z, Y, face,
                       b-a-.074, .139, .042, seed, two_faces=True)
    for wall, z in ((-1, BED_FRONT), (1, BED_REAR)):
        for row, y in enumerate(BOARD_HEIGHTS):
            _plank(g, (0, y, z), X, Y, (0, 0, wall), 1.894, .139, .049,
                   29+row+wall, two_faces=True)


def _frame(g):
    axle = SPEC["axles"][1]
    for side in (-1, 1):
        # A pressed C rail kicks up over the rear axle. The inward return leaves
        # the shadow between rail, mounting blocks and crossbearers visible.
        last = None
        for z, top in ((-2.67, .609), (-2.21, .644), (-1.24, .722), (-.81, .791),
                       (.89, .791), (1.29, .814), (1.88, .814), (2.24, .791), (2.84, .791)):
            section = ((.439, top), (.544, top), (.544, top-.201), (.447, top-.201),
                       (.447, top-.185), (.527, top-.185), (.527, top-.017), (.439, top-.017))
            row = [(side*x, y, z) for x, y in section]
            if last:
                for j, outward in enumerate((Y, (side, 0, 0), (0, -1, 0), (-side, 0, 0),
                                             Y, (-side, 0, 0), (0, -1, 0), (-side, 0, 0))):
                    k = (j+1) % len(row)
                    g.quad(CHANNEL, last[j], row[j], row[k], last[k], outward)
            last = row
        for j in (0, 1, 2):
            g.quad(IRON, row[j], row[j+1], row[6-j], row[7-j], Z)

        g.box(IRON, (side*.976, .920, (BED_FRONT+BED_REAR)/2),
              (.054, .103, BED_REAR-BED_FRONT+.087))
        g.box(CHANNEL, (side*.966, .877, (BED_FRONT+BED_REAR)/2),
              (.104, .019, BED_REAR-BED_FRONT+.082))
        # The exposed spring pack curves up to its two shackles.
        for layer, reach in enumerate((.564, .416, .272)):
            last = None
            for f in (-1, -.53, 0, .53, 1):
                y = .391 - .015*layer + .090*(reach/.564*f)**2
                z = axle + f*reach
                row = [(side*x, y+d, z) for x, d in
                       ((.555, 0), (.632, 0), (.632, -.012), (.555, -.012))]
                if last:
                    for j, normal in enumerate((Y, (side, 0, 0), (0, -1, 0), (-side, 0, 0))):
                        k = (j+1) % len(row)
                        g.quad(CHANNEL, last[j], row[j], row[k], last[k], normal)
                last = row
        for offset in (-.564, .564):
            g.beam(IRON, (side*.581, .472, axle+offset),
                   (side*.524, .634, axle+offset-.043), .033)
        g.box(IRON, (side*.594, .337, axle), (.122, .036, .168))
    for z in (-.862, -.245, .370, .981, 1.612, 2.229, 2.841):
        for side in (-1, 1):
            g.box(CHANNEL, (side*.496, .837, z), (.108, .092, .147))
        g.box(IRON, (0, .926, z), (1.978, .087, .055))
        g.box(CHANNEL, (0, .888, z), (1.948, .013, .100))
    for z in (-1.14, .44, 2.742):
        g.box(CHANNEL, (0, .679, z), (1.060, .146, .067))
    g.cylinder(CHANNEL, (-.752, .372, axle), (.752, .372, axle), .051, 12)
    g.ellipsoid(IRON, (0, .379, axle), (.166, .126, .154), 12, 6)
    g.beam(CHANNEL, (0, .486, -.89), (0, .387, axle-.091), .040)

    # Tank and tool locker hang from separate chassis brackets.
    g.box("#7f8882", (-.704, .618, -.286), (.394, .321, .830), .050)
    for z in (-.546, -.026):
        g.box(CHANNEL, (-.889, .618, z), (.034, .279, .039), .008)
        g.box(CHANNEL, (-.703, .771, z), (.342, .021, .039))
        g.box(CHANNEL, (-.697, .463, z), (.380, .022, .044))
    g.cylinder("dark", (-.817, .778, -.444), (-.839, .805, -.444), .041, 10)
    g.box(IRON, (.711, .642, .042), (.403, .372, .900), .036)
    g.box(CHANNEL, (.909, .640, .042), (.026, .317, .840), .016)
    g.box("#677773", (.922, .641, .042), (.018, .287, .813), .013)
    for z in (-.232, .316):
        g.box("metal", (.935, .719, z), (.013, .062, .067), .004)
        g.beam(CHANNEL, (.944, .731, z-.019), (.944, .731, z+.019), .008)


def _guard_station(angle):
    """Broad crown of a rolled mudguard and its outward normal in the YZ plane."""
    s, c = sin(angle), cos(angle)
    crown = 1 + .32*s*s
    y, dz = .425 + .408*c*crown, .468*s
    ny, nz = .468*c, .408*s*(crown - .64*c*c)
    length = hypot(ny, nz)
    return y, dz, ny/length, nz/length


def _guard_shell(g, side, axle):
    # Offsets follow the bend, preserving the sheet and its folded edges even
    # where the front and rear skirts turn vertical.
    section = ((.708,-.034,CHANNEL), (.708,-.007,IRON), (.716,.002,IRON),
               (.734,.007,IRON), (.978,.009,IRON), (.998,.006,GALV),
               (1.013,.001,GALV), (1.022,-.009,IRON), (1.022,-.028,CHANNEL),
               (1.017,-.036,CHANNEL), (1.011,-.033,CHANNEL), (1.011,-.015,CHANNEL),
               (.982,-.004,CHANNEL), (.732,-.006,CHANNEL), (.719,-.012,CHANNEL),
               (.719,-.034,CHANNEL))
    path = [(.348, -.468, 0, -1)]
    path.extend(_guard_station(i*pi/32) for i in range(-16, 17))
    path.append((.390, .468, 0, 1))

    for (x0, d0, mat), (x1, d1, _) in zip(section, section[1:]+section[:1]):
        width = hypot(x1-x0, d1-d0)
        nx, radial = side*(d0-d1)/width, (x1-x0)/width
        last = None
        for y, dz, ny, nz in path:
            a = (side*x0, y+d0*ny, axle+dz+d0*nz)
            b = (side*x1, y+d1*ny, axle+dz+d1*nz)
            n = (nx, radial*ny, radial*nz)
            if last:
                prev_a, prev_b, prev_n = last
                g.quad(mat, prev_a, prev_b, b, a, n, (prev_n, prev_n, n, n))
            last = a, b, n
    outline = [(x, d) for x, d, _ in section]
    for y, dz, _, nz in (path[0], path[-1]):
        def cut_end(x, d, gap):
            return side*x, y-gap, axle+dz+d*nz
        patch(g, IRON, outline, cut_end, 0, (0, -1, 0), max_step=.36)


def _guard_mounts(g, side, axle):
    # Each stay seats in the inboard fold. Its collar lies below the crown.
    for angle in (-7*pi/32, 7*pi/32):
        y, dz, ny, nz = _guard_station(angle)
        y, z = y-.023*ny, axle+dz-.023*nz
        g.box(IRON, (side*.550, y-.018, z), (.018, .080, .095), .004)
        for off in (-.031, .031):
            g.cylinder(GALV, (side*.558, y-.018, z+off),
                       (side*.565, y-.018, z+off), .008, 6)
        g.beam(CHANNEL, (side*.555, y-.025, z), (side*.692, y, z), .012)
        g.cylinder(IRON, (side*.686, y, z), (side*.714, y, z), .016, 12)


def _mudflap(g, side, axle):
    # The apron laps inside the metal skirt and kicks back slightly at the foot.
    last = None
    for y, dz, inset in ((.423, .465, .007), (.405, .465, 0), (.390, .465, 0),
                         (.218, .477, 0), (.193, .479, 0), (.180, .480, .012)):
        left, right = side*(.731+inset), side*(.995-inset)
        z = axle + dz
        row = [(left, y, z), (right, y, z), (right, y, z-.016), (left, y, z-.016)]
        if last:
            for j, normal in enumerate((Z, (side, 0, 0), (0, 0, -1), (-side, 0, 0))):
                k = (j+1) % len(row)
                g.quad("rubber", last[j], last[k], row[k], row[j], normal)
        else:
            g.quad("rubber", *row, Y)
        last = row
    g.quad("rubber", *last, (0, -1, 0))
    g.box(IRON, (side*.863, .408, axle+.482), (.228, .026, .020), .003)
    for x in (.784, .942):
        g.cylinder(GALV, (side*x, .408, axle+.491), (side*x, .408, axle+.497), .0075, 6)
    g.box("#868f8c", (side*.863, .208, axle+.484), (.220, .022, .017), .003)


def _wheel_guard(g, side):
    axle = SPEC["axles"][1]
    _guard_shell(g, side, axle)
    _guard_mounts(g, side, axle)
    _mudflap(g, side, axle)


def _bed_fittings(g, side):
    outer = side * 1.020
    for z in (BED_FRONT, BED_MID, BED_REAR):
        g.box(IRON, (side*.970, 1.218, z), (.061, .521, .069), .004)
        g.box(GALV, (side*.970, 1.478, z), (.065, .012, .075))
    for z in (-.840, .062, .987, 1.848, 2.813):
        # An empty rectangular stake socket is folded from a U strap. The
        # edge channel supplies its fourth side.
        g.box(IRON, (side*1.047, .947, z), (.014, .118, .099))
        for dz in (-.043, .043):
            g.box(IRON, (side*1.021, .947, z+dz), (.060, .118, .013))
    for a, b in zip((BED_FRONT, BED_MID), (BED_MID, BED_REAR)):
        for z in (a+.302, b-.302):
            g.box(IRON, (side*1.000, 1.234, z), (.015, .440, .063), .004)
            for y in BOARD_HEIGHTS:
                g.cylinder(GALV, (side*1.006, y, z), (side*1.016, y, z), .011, 6)
            g.box(IRON, (side*1.000, .969, z), (.018, .089, .189), .004)
            for dz0, dz1, material in ((-.094, -.052, IRON), (-.049, .049, GALV), (.052, .094, IRON)):
                g.cylinder(material, (outer, 1.012, z+dz0), (outer, 1.012, z+dz1), .021, 10)
        for z, inward in ((a, 1), (b, -1)):
            foot = z + inward*.117
            g.box(IRON, (side*1.000, 1.341, foot), (.015, .077, .081), .004)
            g.beam(GALV, (outer, 1.347, foot), (outer, 1.395, z+inward*.026), .011)
            g.beam(CHANNEL, (side*1.026, 1.346, foot), (side*1.033, 1.286, foot+inward*.044), .014)
            g.box(GALV, (side*1.010, 1.400, z+inward*.020), (.027, .025, .049))
        for z in (a+.478, b-.475):
            points = [(outer, .899, z-.046), (outer+side*.012, .851, z-.043),
                      (outer+side*.014, .834, z-.029), (outer+side*.014, .834, z+.029),
                      (outer+side*.012, .851, z+.043), (outer, .899, z+.046)]
            for start, finish in zip(points, points[1:]):
                g.beam(IRON, start, finish, .009)
            g.box(IRON, (side*1.007, .897, z), (.031, .025, .116))


def _headboard(g):
    lower_z, upper_z = BED_FRONT-.022, BED_FRONT-.070
    for side in (-1, 1):
        posts = [(side*.930, 1.008, lower_z), (side*.930, 1.859, lower_z),
                 (side*.858, 2.137, upper_z), (side*.771, 2.218, upper_z)]
        for start, finish in zip(posts, posts[1:]):
            g.beam(IRON, start, finish, .031)
        g.box(IRON, (side*.930, 1.114, lower_z), (.095, .204, .078), .006)
    g.beam(IRON, (-.782, 2.218, upper_z), (.782, 2.218, upper_z), .031)
    for y, z, width in ((1.517, lower_z, .927), (1.805, lower_z, .927)):
        g.beam(IRON, (-width, y, z), (width, y, z), .019)
    for x in (-.486, 0, .486):
        g.beam(IRON, (x, 1.517, lower_z), (x, 2.212, upper_z), .013)


def _tail(g):
    for side in (-1, 1):
        x = side*.577
        g.box(IRON, (x, 1.222, BED_REAR+.025), (.072, .420, .016), .004)
        for y in BOARD_HEIGHTS:
            g.cylinder(GALV, (x, y, BED_REAR+.031), (x, y, BED_REAR+.042), .011, 6)
        for a, b, mat in ((-.096, -.052, IRON), (-.049, .049, GALV), (.052, .096, IRON)):
            g.cylinder(mat, (x+a, 1.010, BED_REAR+.036), (x+b, 1.010, BED_REAR+.036), .021, 10)
        g.box(IRON, (side*.886, 1.360, BED_REAR+.026), (.083, .079, .019), .005)
        g.beam(GALV, (side*.866, 1.359, BED_REAR+.049), (side*.951, 1.413, BED_REAR+.034), .012)
        g.beam(CHANNEL, (side*.866, 1.359, BED_REAR+.050), (side*.834, 1.296, BED_REAR+.052), .013)
        g.box(IRON, (side*.568, .861, 2.844), (.086, .204, .073))
        g.box(CHANNEL, (side*.711, .760, 2.844), (.462, .166, .093), .012)
        # Two round replaceable lenses share a stamped carrier with a small reverse lamp.
        for offset, material in ((.681, "brake"), (.854, "amber")):
            px = side*offset
            g.cylinder("rubber", (px, .763, 2.886), (px, .763, 2.904), .068, 16)
            g.cylinder(GALV, (px, .763, 2.903), (px, .763, 2.909), .059, 16)
            g.ellipsoid(material, (px, .763, 2.910), (.053, .053, .012), 16, 6)
        g.box("dark", (side*.542, .763, 2.891), (.080, .072, .018), .006)
        g.box("reverse_lens", (side*.542, .763, 2.902), (.062, .052, .012), .005)
        g.beam(CHANNEL, (side*.487, .616, 2.625), (side*.487, .417, 2.870), .042)
    g.box(IRON, (0, .932, BED_REAR), (2.010, .093, .074))
    g.box(CHANNEL, (0, .762, 2.827), (.978, .175, .058), .007)
    g.box("#737d77", (0, .420, 2.889), (1.826, .105, .137), .016)
    for x in (-.751, .751):
        g.box("plate", (x, .422, 2.959), (.218, .034, .005))
    # Reuse the stock plate and its legible lettering on the flatbed's own crossmember.
    plate_face = copy(g)
    plate_face.rear = 2.856
    _plate(plate_face, SPEC, 1, .762)


def _rect(w, h, cut):
    return [(-w+cut, -h), (w-cut, -h), (w, -h+cut), (w, h-cut),
            (w-cut, h), (-w+cut, h), (-w, h-cut), (-w, -h+cut)]


def _front_bumper(g):
    for side in (-1, 1):
        last = None
        path = [(x, None) for x in (0, .204, .334, .483, .639, .778, .868, .915)]
        path += [(.936, z) for z in (-2.866, -2.793, -2.736)]
        for x, z in path:
            rise = smooth(.32, .88, x)
            top, bottom = .650+.077*rise, .340+.062*rise
            row = []
            for y, offset in ((top, .004), (top-.018, .060), (top-.064, .088),
                              (bottom+.053, .088), (bottom+.015, .062), (bottom, .004)):
                pt = (g.end_point(-1, side*x, y, offset) if z is None else
                      g.side_point(z, y, side, offset*.38))
                row.append(pt)
            if last:
                for j, (mat, up) in enumerate(((IRON, .82), ("dark", .45), ("rubber", 0),
                                              ("dark", -.41), (IRON, -.82))):
                    outward = (side*(1 if z else rise*.23), up, -1 if z is None else -.1)
                    g.quad(mat, last[j], row[j], row[j+1], last[j+1], outward)
            last = row
        for j in range(1, len(row)-1):
            g.tri("dark", row[0], row[j], row[j+1], Z)
        face = end_surface(g, -1, side)
        for px in (.550, .795):
            g.cylinder("metal", face(px, .554, .086), face(px, .554, .094), .014, 6)


def _front(g):
    face, fore = end_surface(g, -1), (0, 0, -1)
    hatch = [(-.754, -.061), (-.687, -.090), (.687, -.090), (.754, -.061),
             (.761, .045), (.701, .076), (.405, .093), (-.405, .093), (-.701, .076), (-.761, .045)]
    end_inset(g, -1, 1, 0, 1.251, hatch,
              [(.993, .944, .009, "dark"), (.981, .873, .015, "paint"),
               (.890, .630, .019, "paint")], "paint", max_step=.18)
    intake = [(-.488, .098), (-.457, .128), (.457, .128), (.488, .098), (.471, -.077),
              (.396, -.113), (.199, -.124), (-.199, -.124), (-.396, -.113), (-.471, -.077)]
    end_inset(g, -1, 1, 0, .983, intake,
              [(.987, .947, .018, IRON), (.965, .855, .025, CHANNEL),
               (.933, .757, .012, "dark")], "dark", max_step=.17)
    for y, w in ((.920, .403), (.970, .443), (1.020, .445), (1.070, .427)):
        last = None
        for x in samples(-w, w, .133):
            fade = 1 - abs(x/w)**4
            row = [face(x, y+dy+.007*fade, d) for dy, d in
                   ((-.009, .014), (-.002, .037), (.008, .041), (.014, .029))]
            if last:
                for j, mat in enumerate((CHANNEL, GALV, IRON)):
                    g.quad(mat, last[j], row[j], row[j+1], last[j+1], fore)
            last = row
    # Die-cast wave badge and the two quarter-turn releases on the service hatch.
    for dy in (0, .022):
        stripe(g, "accent", [(-.076, 1.238+dy), (-.036, 1.251+dy), (.005, 1.245+dy),
                            (.042, 1.226+dy), (.075, 1.232+dy)], .011, face, .023, fore)
    for side in (-1, 1):
        sf = end_surface(g, -1, side)
        g.cylinder("dark", sf(.554, 1.210, .016), sf(.554, 1.210, .026), .018, 10)
        stripe(g, GALV, [(.543, 1.206), (.565, 1.215)], .005, sf, .028, fore)
        outline = [(-.183, -.067), (-.160, -.095), (.119, -.095), (.163, -.072),
                   (.177, -.041), (.171, .078), (.147, .102), (-.154, .102), (-.183, .078)]
        end_inset(g, -1, side, .707, .999, outline,
                  [(.981, .948, .020, "metal"), (.953, .880, .030, CHANNEL),
                   (.930, .801, .019, "dark")], "dark")
        end_inset(g, -1, side, .664, 1.000, _rect(.112, .073, .012),
                  [(.980, .951, .034, "metal"), (.924, .858, .041, "chrome"),
                   (.898, .811, .037, "#adb9b8")], "lamp", base_gap=.020)
        for i in range(5):
            x = .587+i*.037
            stripe(g, "#c2cdca", [(x-.008, .950), (x, .994), (x+.001, 1.049)],
                   .007, sf, .041, fore)
        end_inset(g, -1, side, .819, 1.002, _rect(.034, .071, .010),
                  [(.966, .952, .030, "dark"), (.832, .897, .042, "amber")], "amber", base_gap=.021)
        for y in (.976, 1.003, 1.030):
            stripe(g, "#c98140", [(.796, y), (.842, y+.002)], .004, sf, .044, fore)
    _front_bumper(g)
    _plate(g, SPEC, -1, .758)


def flank(z, t):
    door = smooth(-2.862, -2.572, z) * (1-smooth(-1.387, -1.131, z))
    draw = smooth(.31, .49, t) * (1-smooth(.59, .73, t))
    return door * (.010*(1-smooth(.030, .103, abs(t-.775))) - .030*draw)


def _roof(g):
    zs = [z for z in _roof_stations(g, distant=False) if g.header <= z <= g.backlight]
    for side in (-1, 1):
        last = None
        for z in zs:
            x, y, zz = g.cabin_top(z, side)
            row = [(x+side*d, y+dy, zz) for d, dy in
                   ((0, 0), (.020, -.002), (.026, -.010), (.023, -.023), (-.002, -.020))]
            if last:
                for j, mat in enumerate(("accent", "accent", GALV, CHANNEL)):
                    g.quad(mat, last[j], row[j], row[j+1], last[j+1], (side, .60-j*.32, 0))
            last = row
    last = None
    bands = _glass_bands(distant=False)
    for u in (*(-v for v in reversed(bands[1:])), *bands):
        x, y, z = g.cabin_top(g.header, u)
        reach = .027+.035*(1-u*u)
        row = [(x, y, z), (x, y-.001, z-reach*.72), (x, y-.009, z-reach),
               (x, y-.020, z-reach+.002), (x, y-.013, z)]
        if last:
            for j, mat in enumerate(("accent", "accent", GALV, IRON)):
                g.quad(mat, last[j], row[j], row[j+1], last[j+1], (0, .97-j*.57, -.52))
        last = row
    marker_z = g.header + .071
    half_width = g.cabin_top(marker_z, 1)[0]
    footprint = ellipse(.050/half_width, .061, 12)
    for u in (-.82, -.19, 0, .19, .82):
        last = [g.cabin_top(marker_z+dz, u+du, -.002) for du, dz in footprint]
        for scale, height, mat in ((1, .006, "dark"), (.85, .011, "dark"),
                                   (.76, .021, "amber"), (.44, .029, "amber")):
            row = [g.cabin_top(marker_z+dz*scale, u+du*scale, height) for du, dz in footprint]
            for i, (du, dz) in enumerate(footprint):
                j = (i+1) % len(row)
                g.quad(mat, last[i], last[j], row[j], row[i], (du, .04, dz))
            last = row
        top = g.cabin_top(marker_z, u, .032)
        for i, point in enumerate(last):
            g.tri("amber", point, last[(i+1) % len(last)], top, Y)


def _cab_side(g, side):
    outward, face = (side, 0, 0), side_surface(g, side)
    for a, b in ((-2.864, -2.720), (-2.703, -1.347), (-1.326, -1.173)):
        path = [(z, 1.207+.078*(1-smooth(-2.80, -1.73, z))) for z in samples(a, b, .115)]
        stripe(g, "accent", path, .019, face, .006, outward)
        stripe(g, "#ce926c", [(z, y-.024) for z, y in path], .008, face, .005, outward)
    step = [(-2.770, .390), (-2.751, .553), (-2.689, .632), (-2.522, .634),
            (-2.454, .573), (-2.463, .411), (-2.509, .359), (-2.725, .361)]
    patch(g, CHANNEL, step, face, .007, outward)
    stripe(g, "dark", step, .013, face, .011, outward, closed=True)
    for y, a, b in ((.383, -2.722, -2.491), (.495, -2.709, -2.505)):
        last = None
        for z in samples(a, b, .075):
            row = [face(z, y+dy, d) for dy, d in ((0, .008), (.006, .054), (-.018, .057), (-.022, .010))]
            if last:
                for j, mat in enumerate(("metal", GALV, "dark")):
                    g.quad(mat, last[j], row[j], row[j+1], last[j+1], (side, 1-j, 0))
            last = row
    last = None
    for t in (0, .20, .41, .66, .90, .95):
        z = lerp(-2.440, -2.503, t)
        row = [g.cabin_side(z+d, t, side, .005) for d in (-.010, .010)]
        if last:
            g.quad(CHANNEL, *last, row[1], row[0], outward)
        last = row
    # A two-bolt grab handle and a mirror steady are fastened to the cab metal.
    rail = [face(-1.267, y, d) for y, d in
            ((1.084, .004), (1.101, .046), (1.123, .052), (1.300, .048), (1.328, .005))]
    for a, b in zip(rail, rail[1:]):
        g.beam(GALV, a, b, .011)
    mirror_stay(g, side, -2.482, 1.326, IRON, .011)


def detail(g):
    _frame(g)
    _bed_boards(g)
    _headboard(g)
    _tail(g)
    _front(g)
    _roof(g)
    for side in (-1, 1):
        _wheel_guard(g, side)
        _bed_fittings(g, side)
        _cab_side(g, side)
