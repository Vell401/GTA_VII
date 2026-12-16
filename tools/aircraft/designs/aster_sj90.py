"""Aster LX. A privately operated, eight-guest jet parked on the Luma Bay apron.

The station axis runs aft (+Z). Door and window contours are drawn in station
and meridian angle on the pressure shell, with returns to a separate lining.
"""

from functools import lru_cache
from math import asin, atan2, cos, degrees, hypot, pi, sin, sqrt, tau

from architecture.geometry import polygon
from vehicles.geometry import Profile, add, clamp, cross, divisions, dot, lerp, mul, samples, smooth, sub, unit
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Aster LX"
CATEGORY = "Самолёты"
ROLE = "Частный бизнес-джет"
SEATS = 10
DETAIL_VIEW = ((-.043, 2.454, -3.60), (.075, 2.005, -.40))

FLOOR = 1.08
ENTRY_Z = -4.11
HINGE = (-.986, FLOOR, ENTRY_Z)
STAIR_AXIS = (HINGE[0], FLOOR-.022, ENTRY_Z)
STAIR_DISPLACEMENT = .280
RISE = FLOOR/6
GO = .264
NOSE_Z = -5.93
NOSE_HUB = (0, .246, NOSE_Z)
NOSE_AXIS = (0., 1.007, -5.717)
NOSE_OPENING = (-6.492, -5.374125)
GEAR_Z = 1.66
TRACK = 1.795
FAN = (1.72, 2.56, 4.408)
SIDES = ((-1, "L"), (1, "R"))
AXIS_X = (1., 0., 0.)
AXIS_Y = (0., 1., 0.)
AXIS_Z = (0., 0., 1.)
MOTION_SECONDS = {"door": 2.4, "gear": 2.8}
GROUND_CONTACTS = [(0., 0., NOSE_Z)] + [
    (s*TRACK + i*.12, 0., GEAR_Z) for s in (-1, 1) for i in (-1, 1)]
BAYS = (-1.56, 1.38)
PORTS = [round(z+d, 3) for z in BAYS for d in (-.98, 0, .98)]


def _colliders():
    boxes = [
        ((0, 1.53, -8.97), (.52, .43, .73), 0),
        ((0, 1.53, -8.09), (1.16, .91, 1.06), 0),
        ((0, 1.61, -7.03), (1.64, 1.34, 1.08), 0),
        ((0, 1.83, -5.62), (2.12, 1.92, 1.77), 0),
        ((0, .235, NOSE_Z), (.152, .47, .27), 0),
        # Cabin floor, roof and flight deck partition.
        ((0, FLOOR-.18, -.82), (1.75, .36, 7.94), 0),
        ((0, 3.064, -.82), (1.17, .197, 7.94), 0),
        ((0, 1.96, -4.779), (1.87, 1.86, .16), 0),
        ((.901, 1.86, ENTRY_Z), (.64, 1.62, 1.19), 0),
        ((-1.10, 1.90, -.234), (.205, 1.19, 6.718), 0),
        ((1.10, 1.90, -.234), (.205, 1.19, 6.718), 0),
        ((0, 1.92, 3.944), (2.10, 2.05, 2.09), 0),
        ((0, 2.075, 5.67), (1.45, 1.49, 1.41), 0),
        ((0, 2.24, 7.25), (.76, .77, 1.79), 0),
        ((0, 3.46, 6.67), (.284, 1.67, 1.91), 0),
        ((0, 4.83, 7.49), (.179, 1.46, 1.31), 0),
        ((-.855, FLOOR-.026, ENTRY_Z), (.25, .052, .856), 0),
    ]
    indices = {"NoseFork": [4], "EntryGuide": [len(boxes)-1], "EntryStairs": [len(boxes)]}
    # The walking surface passes through the tread noses. The capsule rides
    # a continuous slope in both directions, including at the first riser.
    run = 6*GO
    angle = atan2(FLOOR, run)
    ramp = (HINGE[0]-run*.5, FLOOR*.5, ENTRY_Z)
    indices["EntryRail2"] = [len(boxes)+1, len(boxes)+2]
    for dz, height, width, offset in ((0., .042, .94, -.021), (-.476, .32, .05, .409), (.476, .32, .05, .409)):
        # Stop just above the apron. The platform end stays at the hinge.
        trim = .073 if dz == 0. else .505
        shift = trim*.5 if dz == 0. else 0.
        center = add(ramp, (shift*cos(angle)-offset*sin(angle), shift*sin(angle)+offset*cos(angle), dz))
        boxes.append((center, (hypot(FLOOR, run)-trim, height, width), 0, degrees(angle)))
    for s, name in SIDES:
        for z in BAYS:
            boxes.append(((s*.746, 1.68, z), (.704, 1.185, 2.48), 0))
        indices["Axle"+name] = [len(boxes)+2]
        boxes.extend((
            ((s*.784, 1.922, -3.347), (.579, 1.70, .247), 0),
            ((s*.79, 1.643, 2.722), (.59, 1.13, .484), 0),
            ((s*TRACK, .304, GEAR_Z), (.411, .608, .372), 0),
            ((s*1.72, FAN[1], 5.08), (.915, .94, 1.995), 0),
            ((s*1.72, FAN[1], 6.29), (.66, .64, .51), 0),
            ((s*1.69, .971, 1.097), (1.804, .348, 3.07), -s*18),
            ((s*3.956, 1.142, 1.833), (3.18, .234, 2.229), -s*20),
            ((s*6.129, 1.357, 2.679), (1.61, .154, 1.79), -s*23),
            ((s*7.619, 1.537, 3.328), (1.708, .098, 1.15), -s*24),
            ((s*8.524, 1.945, 3.889), (.217, .785, .689), -s*14),
            ((s*1.675, 5.409, 8.035), (3.681, .131, 1.246), -s*24),
        ))
    # Upper cylinders and lower axle carriages have different travel.
    indices["NoseLeg"] = [len(boxes)]
    boxes.append(((0., .701, -5.816), (.299, .542, .237), 0))
    for s, name in SIDES:
        indices["MainLeg"+name] = [len(boxes)]
        boxes.append(((s*1.725, .714, 1.318), (.205, .522, .241), 0))
    return boxes, indices


COLLIDERS, MOVING_BOXES = _colliders()


def _materials(m):
    rows = {
        "pearl": ("Pearl porcelain lacquer", "#dce0df", .238, .158),
        "blue": ("Midnight sapphire lacquer", "#18253b", .224, .315),
        "slate": ("Smoke blue pearl enamel", "#4b5c75", .293, .38),
        "champagne": ("Champagne leaf inlay", "#e7b775", .255, .54),
        "gold": ("Brushed honey brass", "#c89b5d", .292, .65),
        "frame": ("Graphite windscreen surround", "#141c29", .291, .19),
        "gasket": ("Panel seals and control gaps", "#293039", .775, .015),
        "steel": ("Satin silver airframe alloy", "#acb6bd", .30, .68),
        "chrome": ("Bright plated edge metal", "#d4dfe2", .166, .81),
        "oxide": ("Heat treated titanium", "#606975", .349, .68),
        "shade": ("Deep recesses", "#10161e", .877, .04),
        "rubber": ("Aviation tyre sidewalls", "#252830", .822),
        "glass": ("Smoke blue laminated windscreen", "#355367", .111, .24, 0, .407),
        "port": ("Solar coated cabin panes", "#223c54", .124, .257, 0, .524),
        "red": ("Ruby port lens", "#f54237", .19, .035, .668),
        "green": ("Emerald starboard lens", "#43e8a4", .19, .035, .623),
        "lamp": ("Clear optic", "#ecf9ff", .18, .04, .861),
        "light": ("Cabin opal diffuser", "#ffdda0", .239, .02, .87),
        "linen": ("Fine oyster cabin lining", "#e1d4bc", .592, .015, .048),
        "sand": ("Buckskin suede panels", "#b69874", .77, 0, .057),
        "leather": ("Buttercream nappa", "#ebd9b8", .485, .021, .049),
        "honey": ("Caramel leather gussets", "#b57349", .54, 0, .047),
        "welt": ("Piped saddle seams", "#754531", .58, 0, .033),
        "wood": ("Fumed walnut veneer", "#814732", .304, .034, .062, 1, "wood"),
        "burl": ("Honeywood burr and marquetry", "#b5794b", .321, .025, .049, 1, "wood"),
        "carpet": ("Dusk blue wool runner", "#283647", .93, 0, .028),
        "weave": ("Shorn dove blue pile", "#49586b", .867, 0, .031),
        "strap": ("Graphite restraint webbing", "#423738", .804),
        "dark": ("Pilot anti glare trim", "#323e49", .706, .039),
        "display": ("Avionics glass", "#0f202d", .247, .063, .065),
        "pixel": ("Daylight marks", "#c9ece6", .376, .023, .485),
        "sky": ("Flight horizon", "#427ac8", .389, 0, .356),
        "earth": ("Flight terrain", "#a5643e", .412, 0, .249),
        "radar": ("Navigation chart", "#2e726b", .401, .01, .31),
        "route": ("Route line", "#e880bb", .362, 0, .577),
    }
    return {k: m.mat(*row) for k, row in rows.items()}


def _hinge(pivot, angle, start=0., end=1., axis=AXIS_Z):
    return dict(pivot=pivot, axis=axis, angle=angle, start=start, end=end)


def _shift(delta, start, end):
    return dict(shift=delta, start=start, end=end)


def _park_panel(part, step):
    """Build against the real closed skin first, then swing back around the hinge."""
    axis = unit(step["axis"])
    pivot = step["pivot"]
    angle = -step["angle"]*pi/180

    def turn(v):
        return add(add(mul(v, cos(angle)), mul(cross(axis, v), sin(angle))),
                   mul(axis, dot(axis, v)*(1-cos(angle))))

    for surface in part.surfaces.values():
        surface.vertices = [(add(pivot, turn(sub(q, pivot))), turn(n), uv)
                            for q, n, uv in surface.vertices]
        surface.lookup.clear()


def _steps(a, b, count):
    return [lerp(a, b, i/count) for i in range(count)]+[b]


def _mix(a, b, fraction):
    return tuple(lerp(x, y, fraction) for x, y in zip(a, b))


def _face(m, mat, points, outward, normals=None):
    keep = []
    for i, point in enumerate(points):
        if point != points[i-1]:
            keep.append(i)
    if len(keep) < 3:
        return
    a, b, c = (points[i] for i in keep[:3])
    if dot(cross(sub(b, a), sub(c, a)), outward) < 0:
        keep.reverse()
    m._face(mat, [points[i] for i in keep], normals=[normals[i] for i in keep] if normals else None)


def _sheet(m, mat, rows, facing=None, normals=None):
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for j in range(len(a)-1):
            ns = None
            if normals:
                ns = (normals[i][j], normals[i+1][j], normals[i+1][j+1], normals[i][j+1])
            _face(m, mat, (a[j], b[j], b[j+1], a[j+1]), facing or add(ns[0], ns[2]), ns)


def _panel(m, mat, outline, point, outward):
    ring, tris = polygon(outline)
    vertices = [point(x, y) for x, y in ring]
    for tri in tris:
        _face(m, mat, [vertices[i] for i in tri], outward)


def _oval_ring(width, depth, power, count):
    for i in range(count):
        theta = tau*i/count
        x, y = cos(theta), sin(theta)
        scale = (abs(x)**power+abs(y)**power)**(-1/power)
        yield x*width*scale, y*depth*scale


def _lathe(m, center, axis, profile, segments=32, rays=None):
    """Meridian sections follow +axis outside the part, then turn back through its bore."""
    if rays is None:
        up = (0, 0, 1) if abs(axis[1]) > .95 else (0, 1, 0)
        right = cross(axis, up)
        rays = [add(mul(up, cos(t)), mul(right, sin(t))) for t in _steps(0, tau, segments)[:-1]]
    else:
        segments = len(rays)
    rows = []
    for i, (z, r, _) in enumerate(profile):
        a, b = profile[max(i-1, 0)], profile[min(i+1, len(profile)-1)]
        lead = unit((z-a[0], r-a[1], 0)) if i else (0, 0, 0)
        trail = unit((b[0]-z, b[1]-r, 0)) if i+1 < len(profile) else (0, 0, 0)
        dz, dr, _ = add(lead, trail)
        core = add(center, mul(axis, z))
        rows.append([(add(core, mul(rad, r)), unit(add(mul(rad, dz), mul(axis, -dr)))) for rad in rays])
    for i, (lo, hi) in enumerate(zip(rows, rows[1:])):
        mat = profile[i][2]
        for j in range(segments):
            xyz, ns = zip(lo[j-1], lo[j], hi[j], hi[j-1])
            _face(m, mat, xyz, add(ns[0], ns[2]), ns)


def _outline(horizontal, vertical):
    return ([(u, -1) for u in horizontal[:-1]] + [(1, v) for v in vertical[:-1]]
            + [(u, 1) for u in horizontal[:0:-1]] + [(-1, v) for v in vertical[:0:-1]])


def _rounded(mask, point, power):
    path = []
    for u, v in mask:
        k = (abs(u)**power+abs(v)**power)**(-1/power)
        path.append(point(u*k, v*k))
    return path


# Station, half breadth, waist height, keel and crown. The nose dips below
# the waist and the afterbody lifts above it to clear the tail skid.
SHELL = Profile([
    (-9.36, .008, 1.444, 1.438, 1.452), (-9.330, .108, 1.451, 1.375, 1.545),
    (-9.247, .202, 1.464, 1.310, 1.634), (-9.071, .332, 1.480, 1.219, 1.745),
    (-8.74, .509, 1.503, 1.080, 1.883), (-8.27, .684, 1.529, .976, 1.991),
    (-7.81, .789, 1.564, .917, 2.090), (-7.42, .873, 1.619, .869, 2.173),
    (-7.16, .918, 1.662, .840, 2.238), (-6.84, .973, 1.711, .809, 2.375),
    (-6.29, 1.057, 1.799, .768, 2.726), (-5.85, 1.117, 1.863, .735, 2.937),
    (-5.36, 1.171, 1.913, .711, 3.087), (-4.78, 1.201, 1.931, .701, 3.146),
    (-4.13, 1.21, 1.932, .700, 3.155), (2.71, 1.21, 1.932, .700, 3.155),
    (3.54, 1.19, 1.941, .734, 3.141), (4.11, 1.138, 1.960, .820, 3.104),
    (4.86, 1.021, 2.007, .979, 3.036), (5.71, .832, 2.069, 1.229, 2.939),
    (6.70, .591, 2.146, 1.588, 2.773), (7.38, .397, 2.212, 1.875, 2.620),
    (8.02, .219, 2.266, 2.102, 2.481), (8.39, .13, 2.302, 2.172, 2.432),
])
_section = lru_cache(maxsize=2048)(SHELL)
STRIPE = Profile([
    (-9.36, -.23), (-8.58, -.341), (-7.42, -.292), (-5.21, -.184),
    (-2.77, -.208), (.41, -.301), (2.15, -.314), (3.38, -.252),
    (4.81, -.045), (5.98, .239), (7.17, .613), (8.39, .747),
])
TRIM = -.075
KEEL = -1.303
SILL = -.038
LINTEL = .626
COVE = 1.302
APRON = -1.047
FLIGHT_START = -7.47
DOOR_A, DOOR_B = -4.71, -3.51


def _skin(s, z, t, depth=0.):
    w, y, bottom, top = _section(z)
    r = top-y if t >= 0 else y-bottom
    return (s*(w+depth)*cos(t), y+(r+depth)*sin(t), z)


def _normal(s, z, t, depth=0.):
    d = .00008
    along = sub(_skin(s, z+d, t, depth), _skin(s, z-d, t, depth))
    across = sub(_skin(s, z, t+d, depth), _skin(s, z, t-d, depth))
    return mul(unit(cross(across, along)), -s if depth == TRIM else s)


def _shell(m, mat, s, rows, depth=0.):
    grid = [[_skin(s, z, t, depth) for z, t in row] for row in rows]
    normals = [[_normal(s, z, t, depth) for z, t in row] for row in rows]
    _sheet(m, mat, grid, normals=normals)


def _reveal(m, mat, s, outer, inner, start, end, center=None):
    """Link successive contours of the reveal, including the edge seen from the aisle."""
    a, b = [[_skin(s, z, t, depth) for z, t in path] for path, depth in ((outer, start), (inner, end))]
    for j in range(len(a)):
        face = (a[j-1], a[j], b[j], b[j-1])
        if center:
            into = sub(_skin(s, *center, .5*(start+end)), _mix(a[j], b[j], .5))
            _face(m, mat, face, into)
        else:
            ns = [_normal(s, *path[i], TRIM if end == TRIM else depth) for path, i, depth in (
                (outer, j-1, start), (outer, j, start), (inner, j, end), (inner, j-1, end))]
            _face(m, mat, face, ns[0], ns)


def _pane(m, mat, s, center, path, depth, rings):
    points = [[_mix(center, q, i/rings) for q in path+[path[0]]] for i in range(1, rings+1)]
    _shell(m, mat, s, points, depth)
    for a, b in zip(points[0], points[0][1:]):
        ns = [_normal(s, *pt, depth) for pt in (center, a, b)]
        _face(m, mat, [_skin(s, *pt, depth) for pt in (center, a, b)], ns[0], ns)


def _porthole(m, p, s, center_z):
    center = (center_z, .236)
    mask = _outline(_steps(-1, 1, 8), _steps(-1, 1, 10))
    start = [(center_z+.399*u, lerp(SILL, LINTEL, (v+1)*.5)) for u, v in mask]

    def contour(w, h):
        return _rounded(mask, lambda u, v: (center_z+w*u, center[1]+h*v), 2.23)

    cut = contour(.273, .251)
    band = contour(.260, .241)
    glass = contour(.234, .221)
    surround = contour(.27, .243)
    inner = contour(.31, .264)
    for depth, paint in ((0., "pearl"), (TRIM, "linen")):
        path = cut if depth == 0 else inner
        middle = [_mix(a, b, .5) for a, b in zip(start, path)]
        _reveal(m, p[paint], s, start, middle, depth, depth)
        _reveal(m, p[paint], s, middle, path, depth, depth)
    _reveal(m, p["chrome"], s, cut, band, 0., .008)
    _reveal(m, p["frame"], s, band, glass, .008, -.014, center)
    _reveal(m, p["sand"], s, glass, surround, -.014, -.063, center)
    _reveal(m, p["gold"], s, surround, inner, -.063, TRIM)
    _pane(m, p["port"], s, center, glass, -.014, 4)


def _windscreen(m, p, s):
    # Three swept panes per side, with a slim centre post and a narrow aft quarter light.
    lower = [(-7.205, pi/2), (-6.492, .46), (-5.706, .266), (-5.175, .284)]
    upper = [(-6.276, pi/2), (-5.908, .952), (-5.387, .830), (-4.977, .624)]
    apron = [(z, pi/2) for z in _steps(FLIGHT_START, lower[0][0], 4)[:-1]]
    crown = []

    for k, nx in enumerate((16, 10, 8)):
        def point(u, v):
            foot = _mix(lower[k], lower[k+1], u)
            top = _mix(upper[k], upper[k+1], u)
            z, t = _mix(foot, top, v)
            if k == 0:
                # The low point of the brow meets the centre post almost at right angles.
                z -= (.41-.21*v)*u*(1-u)
            return z, t

        for i in range(nx):
            apron.append(point(i/nx, 0.))
            crown.append(point(i/nx, 1.))
        mask = _outline(_steps(-1, 1, nx), _steps(-1, 1, 12))

        def contour(du, dv, power):
            return _rounded(mask, lambda u, v: point(.5+u*(.5-du), .5+v*(.5-dv)), power)

        outer = [point((u+1)*.5, (v+1)*.5) for u, v in mask]
        cut, rim, glass, inner = (contour(du, dv, 10 if k < 2 else 6) for du, dv in (
            (.011, .033), (.023, .058), (.043, .081), (.029, .055)))
        center = point(.5, .5)
        _reveal(m, p["frame"], s, outer, cut, 0, .001)
        _reveal(m, p["slate"], s, cut, rim, .001, -.003)
        _reveal(m, p["gasket"], s, rim, glass, -.003, -.021, center)
        _reveal(m, p["dark"], s, glass, inner, -.021, TRIM, center)
        _reveal(m, p["frame"], s, outer, inner, TRIM, TRIM)
        _pane(m, p["glass"], s, center, glass, -.021, 7 if k == 0 else 4)
        if k == 0:
            for path, r in ((((.835, .021), (.751, .195), (.447, .185)), .010),
                            (((.143, .143), (.384, .178), (.625, .20), (.795, .21)), .013)):
                tube(m, p["frame"], [_skin(s, *point(u, v), .019) for u, v in path], r, 7)

    apron.extend([_mix(lower[-1], upper[-1], i/12) for i in range(12)])
    joint = [_mix(upper[-1], (DOOR_A, LINTEL), t) for t in _steps(0., 1., 4)]
    apron.extend(joint)
    crown.extend(joint)
    for depth, lower_mat, upper_mat in ((0, "pearl", "pearl"), (TRIM, "dark", "linen")):
        grid = [[(z, a) for a in _steps(SILL, t, 10)] for z, t in apron]
        _shell(m, p[lower_mat], s, grid, depth)
        grid = [[(z, a) for a in _steps(t, COVE, 9)[:-1]+_steps(COVE, pi/2, 4)]
                if t < COVE else [(z, a) for a in _steps(t, pi/2, 13)] for z, t in crown]
        _shell(m, p[upper_mat], s, grid, depth)
    return [z for z, _ in apron]


def _lower_bands(z):
    stripe, = STRIPE(z)
    lift = .86*smooth(3.35, 7.31, z)
    top = SILL+lift
    # A thin pearl break and two fine steps up to the champagne waterline.
    return (("blue", _steps(KEEL, APRON, 4)),
            ("blue", _steps(APRON, stripe-.149, 10)),
            ("pearl", [stripe-.149, stripe-.121]),
            ("slate", [stripe-.121, stripe-.055]),
            ("blue", [stripe-.055, stripe-.030]),
            ("champagne", [stripe-.030, stripe]),
            ("pearl", _steps(stripe, top, 4)))


def _upper_bands(z):
    lift = .86*smooth(3.35, 7.31, z)
    return (_steps(SILL+lift, LINTEL+.62*lift, 10),
            _steps(LINTEL+.62*lift, COVE+.14*lift, 9),
            _steps(COVE+.14*lift, pi/2, 4))


def _doorway(m, p, zs):
    s = -1
    center = (ENTRY_Z, .16)

    def edge(z):
        return [(z, a) for key, seq in _lower_bands(z)[1:] for a in seq[:-1]] + [
            (z, a) for seq in _upper_bands(z)[:2] for a in seq[:-1]] + [(z, COVE)]

    start = ([(z, APRON) for z in zs[:-1]] + edge(zs[-1])[:-1]
             + [(z, COVE) for z in zs[:0:-1]] + edge(zs[0])[:0:-1])
    v = [2*(t-APRON)/(COVE-APRON)-1 for _, t in edge(zs[0])]
    mask = _outline(_steps(-1, 1, len(zs)-1), v)

    def contour(w, h):
        return _rounded(mask, lambda u, t: (ENTRY_Z+w*u, center[1]+h*t), 8)

    frame, edge_trim, seal, cut = (contour(w, h) for w, h in (
        (.571, 1.103), (.556, 1.090), (.523, 1.057), (.505, 1.039)))
    jamb, inner = contour(.504, 1.034), contour(.558, 1.085)
    for i, (a, b) in enumerate(zip(start, frame)):
        t = .5*(a[1]+start[i-1][1])
        paint = next((key for key, section in _lower_bands(a[0]) if section[0] <= t < section[-1]), "pearl")
        corners = (start[i-1], a, b, frame[i-1])
        ns = [_normal(s, *q) for q in corners]
        _face(m, p[paint], [_skin(s, *q) for q in corners], ns[0], ns)
    _reveal(m, p["gasket"], s, frame, edge_trim, 0., -.005)
    _reveal(m, p["chrome"], s, edge_trim, seal, -.005, .006)
    _reveal(m, p["gasket"], s, seal, cut, .006, -.018, center)
    _reveal(m, p["steel"], s, cut, jamb, -.018, TRIM, center)
    _reveal(m, p["linen"], s, start, inner, TRIM, TRIM)
    _reveal(m, p["gold"], s, inner, jamb, TRIM, TRIM)
    header = _skin(s, ENTRY_Z, 1.197, -.041)
    rounded_box(m, p["gold"], header, (.052, .023, .493), .01)
    m.box(p["light"], add(header, (0, -.014, 0)), (.032, .009, .435))
    for dz in (-.535, .535):
        for t in (-.49, .064, .625):
            at = _skin(s, ENTRY_Z+dz, t, .003)
            ellipsoid(m, p["oxide"], at, (.014, .029, .015), 8, 4)
    for t in (.15, .48):
        start = _skin(s, ENTRY_Z-.607, t, -.003)
        tube(m, p["chrome"], [start, add(start, (-.076, 0, -.024))], .022, 10)
    grip = [add(_skin(s, ENTRY_Z-.607, a), (-.069, 0, -.024)) for a in _steps(.15, .48, 5)]
    tube(m, p["blue"], grip, .019, 10)


# The clamshell halves share the meridian just above the gold pinstripe.
DOOR_JOIN = .160
DOOR_ARC = 1.050
LOWER_DOOR = _hinge(_skin(-1, ENTRY_Z, DOOR_JOIN-DOOR_ARC), -102., .40, .93)
UPPER_DOOR = _hinge(_skin(-1, ENTRY_Z, DOOR_JOIN+DOOR_ARC), 65., .745, 1.)


def _rim(m, mat, face, back, center):
    """Join the four matching boundaries of a double skin."""
    for front, rear in ((face[0], back[0]), (face[-1], back[-1]),
                        ([row[0] for row in face], [row[0] for row in back]),
                        ([row[-1] for row in face], [row[-1] for row in back])):
        for i in range(len(front)-1):
            edge = (front[i], front[i+1], rear[i+1], rear[i])
            _face(m, mat, edge, sub(_mix(front[i], front[i+1], .5), center))


def _entry_shell(m, p):
    # A superellipse matches the weather seal on the cut-out. Map its two
    # halves separately to keep the join straight across the full aperture.
    us = _steps(-1., 1., 16)
    for upper, label, step in ((True, "EntryCanopy", UPPER_DOOR), (False, "EntryTray", LOWER_DOOR)):
        part = m.part(label, step["pivot"])
        rows = []
        for u in us:
            z = ENTRY_Z+.520*u
            band = STRIPE(z)[0]
            if upper:
                rings = _steps(DOOR_JOIN, DOOR_JOIN+DOOR_ARC, 16)
            else:
                rings = (_steps(DOOR_JOIN-DOOR_ARC, band-.149, 9)[:-1]
                         + [band-.149, band-.121, band-.055, band-.030]
                         + _steps(band, DOOR_JOIN, 6))
            path = []
            for t in rings:
                v = (t-DOOR_JOIN)/DOOR_ARC
                k = (1+(u*v)**8)**(-1/8)
                path.append((ENTRY_Z+.520*u*k, DOOR_JOIN+v*k*DOOR_ARC))
            rows.append(path)
        paints = (["pearl"]*16 if upper else ["blue"]*9 +
                  ["pearl", "slate", "blue", "champagne"] + ["pearl"]*6)
        face = [[_skin(-1, z, t) for z, t in path] for path in rows]
        inner = [[_skin(-1, z, t, -.047) for z, t in path] for path in rows]
        ns = [[_normal(-1, z, t) for z, t in path] for path in rows]
        for j, paint in enumerate(paints):
            _sheet(part, p[paint], [row[j:j+2] for row in face],
                   normals=[row[j:j+2] for row in ns])
        _sheet(part, p["linen" if upper else "oxide"], inner,
               normals=[[mul(n, -1.) for n in path] for path in ns])
        _rim(part, p["gasket"], face, inner, _skin(-1, ENTRY_Z, .665 if upper else -.325))
        tube(part, p["gasket"], [row[0] for row in face], .005, 7)
        for s in (-1, 1):
            if upper:
                rib = [_skin(-1, ENTRY_Z+s*.432, t, -.048) for t in _steps(.199, 1.054, 12)]
                tube(part, p["gold"], rib, .012, 8)
                tube(part, p["light"], [_skin(-1, ENTRY_Z+s*.388, t, -.051)
                                        for t in _steps(.218, 1.011, 12)], .008, 8)
            else:
                tube(part, p["steel"], [_skin(-1, ENTRY_Z+s*.406, t, -.046)
                                        for t in _steps(-.758, .111, 12)], .021, 8)
        if upper:
            # Recessed exterior latch and a grip on the interior lining.
            at = _skin(-1, ENTRY_Z-.334, .36)
            ellipsoid(part, p["chrome"], at, (.012, .049, .102), 16, 8)
            ellipsoid(part, p["frame"], add(at, (-.009, 0, 0)), (.008, .035, .085), 16, 8)
            tube(part, p["steel"], [add(at, (-.022, .006, z)) for z in (-.061, .052)], .009, 8)
            path = [_skin(-1, ENTRY_Z+z, .283, depth) for z, depth in
                    ((-.16, -.046), (-.156, -.084), (-.139, -.101), (.139, -.101),
                     (.156, -.084), (.16, -.046))]
            tube(part, p["gold"], path, .014, 10)
        _park_panel(part, step)


def _nose_lid(s):
    a, b = [_skin(s, z, KEEL) for z in NOSE_OPENING]
    return _hinge(_mix(a, b, .5), -s*101., .796, 1., axis=sub(b, a))


def _nose_bay(m, p, s, zs):
    z0, z1 = zs[0], zs[-1]
    angles = _steps(-pi/2, KEEL, 4)
    path = ([_skin(s, z0, a) for a in angles[:-1]] + [_skin(s, z, KEEL) for z in zs[:-1]]
            + [_skin(s, z1, a) for a in angles[::-1]])
    top = [(x, 1.05, z) for x, y, z in path]
    for i in range(len(path)-1):
        inside = sub((0, .9, NOSE_Z), path[i])
        _face(m, p["oxide"], (path[i], path[i+1], top[i+1], top[i]), inside)
    m.box(p["shade"], (s*.161, 1.055, .5*(z0+z1)), (.322, .016, z1-z0+.04))
    hinge = _nose_lid(s)
    door = m.part("NoseDoor"+("L" if s < 0 else "R"), hinge["pivot"])
    face = [[_skin(s, z, t) for t in angles] for z in zs]
    lining = [[_skin(s, z, t, -.013) for t in angles] for z in zs]
    ns = [[_normal(s, z, t) for t in angles] for z in zs]
    _sheet(door, p["blue"], face, normals=ns)
    _sheet(door, p["steel"], lining, normals=[[mul(n, -1.) for n in path] for path in ns])
    _rim(door, p["oxide"], face, lining, _skin(s, NOSE_Z, .5*(KEEL-pi/2)))
    tube(door, p["oxide"], [row[0] for row in face], .004, 6)
    for u in (.178, .816):
        z = lerp(z0, z1, u)
        tube(door, p["slate"], [_skin(s, z, a) for a in angles], .009, 7)
        at = _skin(s, z, -1.414)
        ellipsoid(door, p["chrome"], at, (.019, .008, .019), 10, 5)
    _park_panel(door, hinge)


def _end_angles(z):
    # Keep the actual paint-band boundaries on both end caps. Uniform angles
    # here would leave a crescent between the metal rim and the last skin ring.
    bottom = [_steps(-pi/2, KEEL, 4)] + [band for _, band in _lower_bands(z)]
    top = [_steps(SILL, pi/2, 10)] if z < 0 else list(_upper_bands(z))
    return [t for band in bottom+top for t in band[:-1]]+[pi/2]


def _body(m, p):
    fore = divisions([z for z in SHELL.z if z < FLIGHT_START]+[FLIGHT_START], .112)
    stations = [DOOR_B, -3.225, *(round(z+d, 4) for z in PORTS for d in (-.399, .399)), 3.23]
    cells = [[a, b] if i%2 == 0 else _steps(a, b, 8)
             for i, (a, b) in enumerate(zip(stations[1:], stations[2:]))]
    cells.insert(0, stations[:2])
    entry = _steps(DOOR_A, DOOR_B, 12)
    aft = divisions([stations[-1]]+[z for z in SHELL.z if z > stations[-1]], .136)
    middle = [z for cell in cells for z in cell[:-1]]+[stations[-1]]
    for s in (-1, 1):
        front = _windscreen(m, p, s)
        nose = fore[:-1]+front
        lengths = nose[:-1]+entry[:-1]+middle[:-1]+aft
        begin, end = [min(range(len(nose)), key=lambda k: abs(nose[k]-z)) for z in (-6.505, -5.381)]
        for segment in (lengths[:begin+1], lengths[end:]):
            _shell(m, p["blue"], s, [[(z, t) for t in _steps(-pi/2, KEEL, 4)] for z in segment])
        _nose_bay(m, p, s, nose[begin:end+1])
        for segment in (nose, entry, middle, aft):
            # The inner tyres lie under the cabin floor. Cut the old keel
            # and lining back to the new well instead of burying them in rubber.
            zs = sorted(segment+list(WELL_STATIONS)) if segment is middle else segment
            bands = [_lower_bands(z) for z in zs]
            for i, (key, _) in enumerate(bands[0]):
                if segment is entry and s < 0 and i > 0:
                    continue
                layers = [(key, 0.)]
                if i > 0 and (segment is entry or segment is middle):
                    layers.append(("sand", TRIM))
                rows = [[(z, t) for t in band[i][1]] for z, band in zip(zs, bands)]
                for paint, depth in layers:
                    if segment is not middle or i > 1:
                        _shell(m, p[paint], s, rows, depth)
                        continue
                    a, b = (zs.index(z) for z in WELL_STATIONS)
                    _shell(m, p[paint], s, rows[:a+1], depth)
                    _shell(m, p[paint], s, rows[b:], depth)
                    if i == 1:
                        t0 = asin((1.054-1.932)/(1.232+depth))
                        cover = [[(row[0][0], t0), *[q for q in row if q[1] > t0]] for row in rows[a:b+1]]
                        _shell(m, p[paint], s, cover, depth)
        trim_angles = [t for _, band in _lower_bands(DOOR_A)[1:] for t in band[:-1]]+[SILL]
        _shell(m, p["dark"], s, [[(z, t) for t in trim_angles] for z in front], TRIM)
        _shell(m, p["pearl"], s, [[(z, t) for t in _steps(SILL, pi/2, 10)] for z in fore])
        for i in range(3):
            _shell(m, p["pearl"], s, [[(z, t) for t in _upper_bands(z)[i]] for z in aft])
            for depth, paint in ((0., "pearl"), (TRIM, "linen")):
                if i == 2 or s > 0:
                    _shell(m, p[paint], s, [[(z, t) for t in _upper_bands(z)[i]] for z in entry], depth)
                segments = [middle] if i else [c for c in cells if len(c) == 2]
                for segment in segments:
                    _shell(m, p[paint], s, [[(z, t) for t in _upper_bands(z)[i]] for z in segment], depth)
        for z in PORTS:
            _porthole(m, p, s, z)
        z = SHELL.z[0]
        a = [_skin(s, z, t) for t in _end_angles(z)]
        for q, r in zip(a, a[1:]):
            _face(m, p["pearl"], ((0, 1.444, z), q, r), (0, 0, -1))
        # Radome joint and two recessed static ports.
        tube(m, p["slate"], [_skin(s, -7.87, t, .001) for t in _steps(-pi/2, pi/2, 36)], .005, 6)
        for z in (-7.41, -7.306):
            at = _skin(s, z, .044)
            ellipsoid(m, p["steel"], at, (.007, .023, .023), 10, 5)
            ellipsoid(m, p["frame"], add(at, (s*.005, 0., 0.)), (.006, .009, .009), 8, 4)
    _doorway(m, p, entry)
    angles = _end_angles(SHELL.z[-1])
    rays = [(cos(t), sin(t), 0) for t in angles] + [(-cos(t), sin(t), 0) for t in angles[-2:0:-1]]
    _lathe(m, (0, 2.302, 0), (0, 0, 1), [
        (8.39, .13, p["oxide"]), (8.433, .121, p["chrome"]), (8.442, .104, p["shade"]),
        (8.431, .092, p["shade"]), (8.29, .088, p["shade"]), (8.285, 0, None)], rays=rays)


def _stairs(m, p):
    _entry_shell(m, p)
    stair = m.part("EntryStairs", HINGE)
    guide = m.part("EntryGuide", STAIR_AXIS)
    rails = [stair]+[m.part("EntryRail%d" % i, STAIR_AXIS) for i in range(1, 5)]
    x, y, z = HINGE
    tip = x-6*GO
    toe = m.part("EntryToe", TOE_JOINT["pivot"])
    # Slide the piano hinge into the floor channel after the treads have lifted.
    guide.box(p["oxide"], (x+.124, y-.023, z), (.316, .041, .706))
    guide.box(p["steel"], (x+.127, y-.004, z), (.306, .016, .808))
    for i in range(7):
        a = z-.413+i*.118
        tube(stair if i%2 else guide, p["chrome"], [(x, y-.022, a), (x, y-.022, a+.113)], .028, 12)
    for sign in (-1, 1):
        edge = z+.454*sign
        side = [(x-.04, y-.136), (x-.169, y-.006), (x-GO, y-.005),
                (tip+.019, RISE-.022), (tip+.161, .008), (tip+.256, .008)]
        stair.profile(p["blue"], side, edge-.036, edge+.036)
        stair.beam(p["champagne"], (x-GO, y-.042, edge+.036*sign),
                   (tip+.036, RISE-.050, edge+.036*sign), .012, .023)
        stair.beam(p["chrome"], (x-GO, y-.012, edge), (tip+.033, RISE-.032, edge), .082, .026)
        # Coaxial sleeves nest down beside the stringer before the lower leaf closes.
        for base_x, base_y in ((x-GO-.031, y), (tip+.241, RISE)):
            base = (base_x, base_y-.071, edge)
            tube(stair, p["gold"], [add(base, (0, -.012, -.047)), add(base, (0, -.012, .047))], .031, 10)
            for i, section in enumerate(rails):
                start = add(base, (0, i*.161, 0))
                tube(section, p["chrome" if i else "oxide"], [start, add(start, (0, .195, 0))],
                     .028-.003*i, 10)
                tube(section, p["gold"], [add(start, (0, .179, 0)), add(start, (0, .191, 0))],
                     .030-.003*i, 10)
        rail = [(x-GO-.031, y+.733, edge), (x-GO-.038, y+.796, edge),
                (x-GO-.067, y+.828, edge), (x-GO-.14, y+.817, edge),
                (tip+.372, RISE+.855, edge), (tip+.272, RISE+.801, edge),
                (tip+.24, RISE+.774, edge), (tip+.241, RISE+.727, edge)]
        tube(rails[4], p["chrome"], rail, .022, 12)
        tube(rails[4], p["welt"], rail[2:6], .028, 12)
        tube(rails[2], p["steel"], [(x-GO-.031, y+.326, edge), (tip+.241, RISE+.326, edge)], .008, 8)
    stair.beam(p["steel"], (x-.046, y-.138, z), (tip+.189, .058, z), .893, .069)
    for i in range(6):
        x0, y0 = x-(i+.5)*GO, y-i*RISE
        stair.box(p["steel"], (x0, y0-.033, z), (GO, .057, .866))
        rounded_box(stair, p["carpet"], (x0, y0-.007, z), (GO-.01, .021, .841), .006)
        for dx in (-.109, -.083, -.057):
            stair.box(p["weave"], (x0+dx, y0+.004, z), (.01, .006, .803))
        stair.box(p["champagne"], (x0-GO*.5, y0-.018, z), (.009, .028, .868))
        riser = toe if i == 5 else stair
        riser.box(p["slate"], (x0-GO*.5+.023, y0-.099, z), (.021, .157, .856))
        riser.box(p["light"], (x0-GO*.5+.009, y0-.066, z), (.011, .015, .63))


# Running span, lateral offset, height, leading edge, trailing edge and section thickness.
WING = Profile([
    (.695, .695, .816, -1.285, 2.981, .302),
    (1.102, 1.102, .924, -.878, 2.867, .379),
    (1.43, 1.43, .954, -.652, 2.806, .358),
    (2.12, 2.12, 1.014, -.289, 2.774, .338),
    (2.75, 2.75, 1.068, .057, 2.800, .287),
    (3.74, 3.74, 1.151, .608, 2.978, .227),
    (5.83, 5.83, 1.327, 1.759, 3.468, .159),
    (7.53, 7.53, 1.482, 2.695, 3.876, .113),
    (7.99, 7.99, 1.542, 2.962, 3.985, .106),
    (8.19, 8.184, 1.594, 3.109, 4.03, .094),
    (8.37, 8.333, 1.691, 3.263, 4.079, .083),
    (8.54, 8.437, 1.829, 3.417, 4.13, .073),
    (8.91, 8.584, 2.173, 3.736, 4.246, .058),
    (9.16, 8.68, 2.415, 3.951, 4.323, .044),
    (9.229, 8.706, 2.468, 4.047, 4.318, .025),
])
FIN = Profile([
    (2.409, 0, 2.409, 4.104, 7.56, .46),
    (2.934, 0, 2.934, 4.442, 7.811, .414),
    (3.094, 0, 3.094, 4.817, 7.853, .387),
    (3.33, 0, 3.33, 5.286, 7.934, .355),
    (3.77, 0, 3.77, 5.766, 8.025, .296),
    (4.72, 0, 4.72, 6.405, 8.215, .207),
    (5.37, 0, 5.37, 6.789, 8.322, .167),
    (5.534, 0, 5.534, 6.989, 8.281, .123),
])
TAIL = Profile([
    (0, 0, 5.434, 6.639, 8.392, .216),
    (.276, .276, 5.427, 6.82, 8.396, .197),
    (1.227, 1.227, 5.404, 7.339, 8.614, .142),
    (2.762, 2.762, 5.344, 8.195, 9.018, .078),
    (3.35, 3.35, 5.314, 8.568, 9.168, .053),
    (3.545, 3.545, 5.307, 8.743, 9.16, .038),
    (3.628, 3.628, 5.303, 8.893, 9.115, .018),
])
PYLON = Profile([
    (.622, .622, 2.265, 3.755, 5.932, .306),
    (1.056, 1.056, 2.338, 3.891, 5.787, .247),
    (1.218, 1.218, 2.414, 4.289, 5.605, .178),
])
CHORD = [0., .004, .013, .029, .047, .057, .082, .127, .207, .31, .413, .483,
         .564, .644, .727, .761, .767, .806, .905, .982, 1.]
WELL_X = (1.635, 2.186)
WELL_Q = (.483, .727)
WELL_STATIONS = (1.022, 1.861)
WELL_RIB = Profile([
    (0., .608), (.134, .620), (.26, .637), (.383, .574), (.510, .538),
    (.625, .530), (.749, .516), (.856, .517), (.963, .529), (1.068, .563),
    (1.194, .635), (1.285, .713), (1.393, .786),
])


@lru_cache(maxsize=3072)
def _ribs(profile, span):
    span = clamp(span, profile.z[0], profile.z[-1])
    x, y, leading, trailing, thick = profile(span)
    a, b = profile(span-.0001), profile(span+.0001)
    up = unit((a[1]-b[1], b[0]-a[0], 0))
    return x, y, leading, trailing, thick, up


def _foil(profile, s, span, q, face, offset=0):
    x, y, a, b, t, normal = _ribs(profile, span)
    # A finite trailing edge keeps the upper and lower skins apart near the hinges.
    radius = 5*t*(.2969*sqrt(max(q, 0))-.126*q-.3516*q*q+.2843*q**3-.1015*q**4)+.003*q
    camber = (.044*(b-a)*q*(1-q) if profile is WING else 0)
    d = camber+face*(radius+offset)
    height = y+normal[1]*d
    if profile is WING and face > 0 and span < 1.102 and WELL_Q[0] <= q <= WELL_Q[1]:
        height = max(height, 1.054)
    return s*(x+normal[0]*d), height, lerp(a, b, q)


def _foil_normal(profile, s, span, q, face):
    def point(u, v):
        return _foil(profile, s, u, v, face)
    du = sub(point(span+.0001, q), point(span-.0001, q))
    dv = sub(point(span, q+.00001), point(span, q-.00001))
    return mul(unit(cross(dv, du)), s*face)


def _main_lid(s):
    a, b = [_foil(WING, s, WELL_X[1], q, -1) for q in WELL_Q]
    return _hinge(_mix(a, b, .5), -s*82., .753, 1., axis=sub(b, a))


def _fold_axis(s, x):
    return s*x, WELL_RIB(x)[0], .5*sum(WELL_STATIONS)


def _wing_well(m, p, s, spans):
    suffix = "L" if s < 0 else "R"
    qs = [q for q in CHORD if WELL_Q[0] <= q <= WELL_Q[1]]
    root = [x for x in spans if 1.43 <= x <= WELL_X[0]]
    inside = (s*TRACK, 1., GEAR_Z)

    def chine(x, q):
        if x >= 1.43:
            return _foil(WING, s, x, q, -1)
        y, = WELL_RIB(x)
        z = lerp(*WELL_STATIONS, (q-WELL_Q[0])/(WELL_Q[1]-WELL_Q[0]))
        return s*x, y, z

    def n(x, q):
        if x >= 1.43:
            return _foil_normal(WING, s, x, q, -1)
        dy = WELL_RIB(x+.001)[0]-WELL_RIB(x-.001)[0]
        return unit((s*dy, -.002, 0))

    # The inner gear fairing doubles as a three-leaf folding door. It sits
    # flush with wheels down, then folds clear to admit the paired tyres.
    columns = WELL_RIB.z+root
    for a, b, name in ((0., .26, ""), (.26, .856, "KeelDoor"), (.856, 1.285, "BayDoor"),
                       (1.285, WELL_X[0], "BayLip"), (WELL_X[0], WELL_X[1], "StrutDoor")):
        outboard = name == "StrutDoor"
        xx = [u for u in (spans if outboard else columns) if a <= u <= b]
        skin = [[chine(u, q) for q in qs] for u in xx]
        normals = [[n(u, q) for q in qs] for u in xx]
        if not name:
            _sheet(m, p["blue"], skin, normals=normals)
            continue
        axis = _main_lid(s) if outboard else None
        panel = m.part(name+suffix, axis["pivot"] if axis else _fold_axis(s, a))
        back = [[add(point, (0, .014, 0)) for point in row] for row in skin]
        _sheet(panel, p["pearl" if outboard else "blue"], skin, normals=normals)
        _sheet(panel, p["steel"], back, normals=[[mul(v, -1.) for v in row] for row in normals])
        _rim(panel, p["oxide"], skin, back, _mix(skin[0][0], skin[-1][-1], .5))
        tube(panel, p["gasket"], skin[0], .004, 6)
        if outboard:
            for q in (.525, .694):
                path = [_foil(WING, s, x, q, -1, -.014) for x in _steps(a+.047, b-.012, 9)]
                tube(panel, p["oxide"], path, .016, 8)
                ellipsoid(panel, p["chrome"], path[0], (.031, .021, .031), 12, 6)
            _park_panel(panel, axis)

    # Structural roof and end bulkheads. The inboard cavity extends under
    # the cabin floor so the paired tyres lie sideways without scaling.
    inner = columns[columns.index(.26):]+[x for x in spans if WELL_X[0] < x <= WELL_X[1]]
    low = [[chine(u, q) for q in qs] for u in inner]
    roof = [[(x, 1.055, z) for x, _, z in row] for row in low]
    _sheet(m, p["shade"], roof, (0, -1, 0))
    for j in (0, -1):
        _sheet(m, p["oxide"], [low[j], roof[j]], sub(inside, low[j][1]))
        _sheet(m, p["oxide"], [[row[j] for row in skin] for skin in (low, roof)],
               (0, 0, 1 if j == 0 else -1))
        # Fore and aft fillets blend the moving blister back into the belly.
        q = WELL_Q[j]
        layers = []
        for f in _steps(0., 1., 7):
            row = []
            for u in columns:
                x, y, z = chine(u, q)
                dz = (-.845 if j == 0 else .811)*f*(1-.83*smooth(1.18, 1.63, u))
                row.append((x, lerp(y, .899, smooth(.10, 1., f)), z+dz))
            layers.append(row)
        _sheet(m, p["blue"], layers, (0, -1, 0))


def _flying_surface(m, p, profile, s):
    spans = list(profile.z)
    split = []
    if profile is WING:
        spans += [*WELL_X, 8.132, 8.301, 8.86, 8.952]
        split = [("Flap", 1.43, 5.83), ("Aileron", 5.83, 7.99)]
    elif profile is FIN:
        split = [("Rudder", 2.934, 5.37)]
    elif profile is TAIL:
        split = [("Elevator", .276, 3.35)]
    spans = divisions(spans, .398 if profile is WING else .258)
    suffix = "L" if s < 0 else "R"
    if profile is WING:
        _wing_well(m, p, s, spans)
    controls = {}
    for key, a, b in split:
        name = key if profile is FIN else key+suffix
        controls[key] = m.part(name, _foil(profile, s, a, .767, 0))
    for face in (-1, 1):
        for i, u in enumerate(spans[:-1]):
            v = spans[i+1]
            control = next((controls[k] for k, a, b in split if a <= u < b), None)
            for j, q in enumerate(CHORD[:-1]):
                r = CHORD[j+1]
                if (profile is WING and face < 0 and u < WELL_X[1]
                        and WELL_Q[0] <= q < WELL_Q[1]):
                    continue
                target = control if control and q >= .767 else m
                paint = "pearl"
                if profile is FIN:
                    paint = "blue"
                if profile is WING and u >= 8.132:
                    paint = "blue" if u < 8.86 or u >= 8.952 else "champagne"
                if q < .047:
                    paint = "chrome" if q < .029 else "steel"
                if (q == .761 and control) or (q == .047 and profile is WING and u < 7.99):
                    paint = "oxide"
                uv = ((u, q), (v, q), (v, r), (u, r))
                xyz = [_foil(profile, s, a, b, face) for a, b in uv]
                ns = [_foil_normal(profile, s, a, b, face) for a, b in uv]
                _face(target, p[paint], xyz, add(ns[0], ns[2]), ns)
            if face == 1:
                xyz = [_foil(profile, s, a, 1., f) for a, f in ((u, -1), (v, -1), (v, 1), (u, 1))]
                _face(control or m, p["oxide"], xyz, (0, 0, 1))
    for u, step in ((spans[-1], -.04), (spans[0], .04)):
        end = sub(_foil(profile, s, u, .3, 0), _foil(profile, s, u+step, .3, 0))
        if profile is WING and u == spans[0]:
            for a, b in ((0., WELL_Q[0]), (WELL_Q[1], 1.)):
                _sheet(m, p["steel"], [[_foil(profile, s, u, q, f)
                                         for q in CHORD if a <= q <= b] for f in (-1, 1)], end)
        else:
            _sheet(m, p["steel"], [[_foil(profile, s, u, q, face) for q in CHORD] for face in (-1, 1)], end)

    if profile is WING:
        for u in (2.754, 4.10, 5.56, 7.044):
            # Foil access seams and slender flap-track canoes.
            path = [_foil(profile, s, u, q, 1, .001) for q in CHORD if .047 <= q <= .982]
            tube(m, p["oxide"], path, .0045, 5)
            if u < 6:
                at = _foil(profile, s, u, .816, -1)
                ellipsoid(m, p["pearl"], at, (.065, .088, .582 if u < 5 else .506), 20, 8)
        nav = _foil(WING, s, 8.258, .032, 0)
        ellipsoid(m, p["frame"], nav, (.093, .093, .153), 16, 8)
        ellipsoid(m, p["red" if s < 0 else "green"], add(nav, (s*.034, .003, -.081)),
                  (.084, .067, .113), 16, 8)
        ellipsoid(m, p["lamp"], _foil(WING, s, 8.274, .975, 0), (.04, .043, .081), 12, 6)
        lamp = _foil(WING, s, 1.78, .008, 0)
        ellipsoid(m, p["frame"], lamp, (.185, .091, .105), 16, 8)
        for dx in (-.06, .06):
            ellipsoid(m, p["lamp"], add(lamp, (dx*s, -.003, -.082)), (.053, .053, .041), 12, 6)


def _swift(m, p, point, outward):
    # Three tapered flight feathers. The same mark is inlaid in the cabin door.
    for key, path in (
        ("champagne", [(-.59, -.29), (-.37, -.19), (-.216, .016), (-.024, .053),
                       (.47, .463), (.305, .129), (-.119, -.162), (-.328, -.244)]),
        ("pearl", [(-.198, -.165), (.359, .093), (.619, .23), (.412, -.008), (.054, -.169)]),
        ("champagne", [(-.19, -.203), (.195, -.204), (.44, -.119), (.251, -.267), (.063, -.284)]),
    ):
        _panel(m, p[key], path, point, outward)


def _fairing(m, p):
    # The canoe carries the entire inner chord of the low wing. Its depth
    # is independent of the lower lobe of the pressure hull.
    body = Profile([
        (-2.133, .116, .829, .747, .911), (-1.88, .538, .837, .704, .946),
        (-1.505, .905, .851, .669, .996), (-1.155, 1.052, .856, .646, 1.018),
        (-.675, 1.194, .855, .62, 1.041), (-.112, 1.243, .849, .613, 1.05),
        (.951, 1.264, .849, .617, 1.05), (1.835, 1.223, .852, .636, 1.05),
        (2.335, 1.129, .853, .66, 1.024), (2.875, .981, .858, .693, .99),
        (3.205, .800, .86, .721, .968), (3.559, .511, .878, .782, .965),
        (3.891, .095, .922, .877, .984),
    ])
    angles = _steps(-pi/2, pi/2, 20)
    stations = divisions([*body.z, *WELL_STATIONS], .243)
    for s in (-1, 1):
        def point(z, a):
            w, y, low, high = body(z)
            return s*w*cos(a), y+(high-y if a >= 0 else y-low)*sin(a), z

        def normal(z, a):
            along = sub(point(z+.0001, a), point(z-.0001, a))
            across = sub(point(z, a+.0001), point(z, a-.0001))
            return mul(unit(cross(across, along)), s)

        for front, aft in ((stations[0], WELL_STATIONS[0]), (WELL_STATIONS[1], stations[-1])):
            zz = [z for z in stations if front <= z <= aft]
            _sheet(m, p["blue"], [[point(z, t) for t in angles] for z in zz],
                   normals=[[normal(z, t) for t in angles] for z in zz])


def _surfaces(m, p):
    _fairing(m, p)
    for s in (-1, 1):
        for profile in (WING, PYLON, TAIL):
            _flying_surface(m, p, profile, s)
    _flying_surface(m, p, FIN, 1)
    for s in (-1, 1):
        def place(dx, dy):
            y = 4.377+dy*1.532
            a, b = FIN(y)[2:4]
            q = (6.954+dx*1.313+dy*.417-a)/(b-a)
            return _foil(FIN, 1, y, q, -s, .022)
        _swift(m, p, place, (s, 0, 0))
        for a, b in ((3.235, 3.286), (3.327, 3.446)):
            rows = []
            for t in (a, b):
                rows.append([_foil(FIN, 1, t+.11*q+.242*q**2, q, -s, .006) for q in CHORD[3:-1]])
            _sheet(m, p["champagne" if a < 3.30 else "slate"], rows, (s, 0, 0))
    ellipsoid(m, p["blue"], (0, 5.434, 7.611), (.191, .20, 1.014), 26, 12)
    ellipsoid(m, p["lamp"], (0, 5.43, 8.584), (.075, .082, .095), 16, 8)
    for z, y, direction in ((-.36, 3.157, 1), (5.54, 1.202, -1)):
        ellipsoid(m, p["oxide"], (0, y, z), (.108, .033, .126), 16, 6)
        ellipsoid(m, p["red"], (0, y+direction*.019, z), (.074, .054, .081), 16, 8)
    for z, y in ((-3.105, 3.127), (2.632, 3.132)):
        m.prism(p["pearl"], [(-.019, z-.168), (.019, z-.168), (.013, z+.098), (-.013, z+.098)], y, y+.059)
        m.beam(p["pearl"], (0, y+.037, z-.018), (0, y+.196, z+.086), .027, .117)


# Intake, fan disk and exhaust share an axis parallel to Z. The fan, spinner
# and spiral are one moving mesh, reused by the opposite engine.
COWL = [
    (4.454, .447, "shade"), (4.252, .446, "oxide"), (4.138, .448, "steel"),
    (4.061, .452, "chrome"), (4.016, .463, "chrome"), (3.989, .486, "chrome"),
    (3.985, .503, "chrome"), (3.996, .526, "chrome"), (4.019, .541, "chrome"),
    (4.074, .559, "steel"), (4.131, .570, "blue"), (4.168, .575, "champagne"),
    (4.212, .579, "blue"), (4.476, .594, "blue"), (4.683, .596, "blue"),
    (5.029, .591, "blue"), (5.451, .576, "blue"), (5.820, .548, "blue"),
    (5.897, .538, "champagne"), (5.926, .535, "slate"), (5.978, .527, "gasket"),
    (5.990, .525, "pearl"), (6.256, .467, "pearl"), (6.405, .414, "chrome"),
    (6.438, .399, "oxide"), (6.442, .38, "shade"), (6.077, .354, "shade"),
    (6.073, 0, "shade"),
]
ENGINE = Profile([(z, r) for z, r, _ in COWL[7:24]])


def _registration(m, p, s):
    strokes = {
        "L": [[(.053, 1), (.053, 0), (.62, 0)]],
        "B": [[(.053, 0), (.053, 1), (.413, 1), (.561, .945), (.619, .833),
               (.619, .69), (.548, .575), (.409, .52), (.085, .52)],
              [(.405, .52), (.558, .475), (.644, .365), (.644, .17),
               (.571, .067), (.441, 0), (.046, 0)]],
        "-": [[(.06, .429), (.521, .429)]],
        "2": [[(.057, .748), (.091, .901), (.241, 1), (.433, 1), (.571, .907),
               (.609, .789), (.582, .642), (.476, .54), (.16, .327), (.058, .219), (.058, 0), (.655, 0)]],
        "7": [[(.014, 1), (.654, 1), (.186, -.015)]],
        "X": [[(.026, 1.016), (.683, -.017)], [(.656, 1.021), (.017, -.018)]],
    }

    def point(u, v):
        z, dy = 5.041-s*.255*(u-2.51), .238*(v-.5)
        r, = ENGINE(z)
        return s*(FAN[0]+sqrt(r*r-dy*dy)+.007), FAN[1]+dy, z

    for j, letter in enumerate("LB-27X"):
        for path in strokes[letter]:
            rows = []
            for i, (x, y) in enumerate(path):
                a, b = path[max(i-1, 0)], path[min(i+1, len(path)-1)]
                px, py = x-a[0], y-a[1]
                qx, qy = b[0]-x, b[1]-y
                before = unit((px, py, 0)) if i else (0, 0, 0)
                after = unit((qx, qy, 0)) if i+1 < len(path) else (0, 0, 0)
                u, v, _ = mul(add(before, after), .059/(1+dot(before, after)))
                rows.append([(.866*j+x-k*v+.081*y, y+k*u) for k in (-1, 1)])
            # Subdivide long stems on the engine meridian. A chord between
            # the ends would be buried inside the curved nacelle.
            draped = [[point(*q) for q in rows[0]]]
            for a, b in zip(rows, rows[1:]):
                subdivisions = max(1, int(abs(b[0][1]-a[0][1])/.22)+1)
                for t in _steps(0., 1., subdivisions)[1:]:
                    draped.append([point(*_mix(q, r, t)) for q, r in zip(a, b)])
            _sheet(m, p["pearl"], draped, (s, 0, 0))


def _engines(m, p):
    def shell(dst, center, profile, n=48):
        _lathe(dst, center, (0, 0, 1), [(z, r, p[paint]) for z, r, paint in profile], n)

    for s in (-1, 1):
        center = (s*FAN[0], FAN[1], 0)
        shell(m, center, COWL, 56)
        shell(m, center, [(6.111, .302, "oxide"), (6.414, .30, "oxide"),
                          (6.551, .282, "steel"), (6.628, .246, "chrome"),
                          (6.636, .236, "shade"), (6.602, .214, "shade"),
                          (6.338, .207, "shade"), (6.337, 0, "shade")], 40)
        shell(m, center, [(6.305, .163, "oxide"), (6.521, .146, "oxide"),
                          (6.722, .103, "oxide"), (6.889, .047, "steel"), (6.916, 0, "steel")], 36)
        shell(m, center, [(4.518, 0, "shade"), (4.518, .465, "shade")], 40)
        _registration(m, p, s)
        for z in (4.407, 5.671):
            r, = ENGINE(z)
            for k in (0, 1):
                at = (s*(FAN[0]+.336+k*.066), FAN[1]-sqrt(r*r-(.336+k*.066)**2), z)
                ellipsoid(m, p["steel"], at, (.024, .023, .056), 8, 4)
    center = (-FAN[0], FAN[1], 0)
    rotor = m.part("EngineFanL", (-FAN[0], *FAN[1:]))
    m.instance("EngineFanR", "EngineFanL", FAN)
    shell(rotor, center, [(4.199, 0, "frame"), (4.209, .029, "frame"),
                           (4.252, .069, "frame"), (4.317, .106, "frame"),
                           (4.374, .125, "chrome"), (4.392, .13, "oxide"),
                           (4.479, .134, "oxide")], 32)
    for j in range(19):
        rows = []
        for u in _steps(0., 1., 6):
            row = []
            for v in (0., .14, .54, 1.):
                r = lerp(.118, .444, u)
                theta = tau*j/19+.432*u-.291*u*u+.255*v+.151*(1-u)*v
                dz = FAN[2]+.049*u*u-.112*u*(1-u)+.087*v-.056
                row.append(add(center, (r*cos(theta), r*sin(theta), dz)))
            rows.append(row)
        for a, b, mat in ((0, 2, "chrome"), (1, 4, "oxide")):
            _sheet(rotor, p[mat], [row[a:b] for row in rows], (0, 0, -1))
    spiral = []
    for t in _steps(0., 1., 24):
        r = .011+.1*t
        z = 4.197+10.2*r*r
        spiral.append([add(center, ((r+d)*cos(6.32*t), (r+d)*sin(6.32*t), z-.008+1.32*d))
                       for d in (-.006, .006)])
    _sheet(rotor, p["pearl"], spiral, (0, 0, -1))


def _tyre(m, p, name, center, width):
    wheel = m.part(name, center)
    radius = center[1]

    def spindle(profile, n=32):
        _lathe(wheel, center, (1, 0, 0), [(width*x, radius*r, p[key]) for x, r, key in profile], n)

    cheek = [(.0, 1, "rubber"), (.047, 1, "shade"), (.075, .975, "shade"),
             (.103, 1., "rubber"), (.262, .989, "rubber"), (.377, .953, "rubber"),
             (.463, .878, "rubber"), (.50, .764, "rubber"), (.456, .573, "rubber")]
    flank = [(-x, r, cheek[j-1][2]) for j, (x, r, _) in enumerate(cheek)][::-1]
    spindle(flank[:-1]+cheek, 36)
    spindle([(-.392, 0, "oxide"), (-.393, .416, "steel"), (-.454, .478, "chrome"),
             (-.466, .531, "steel"), (-.455, .619, "steel"), (.455, .619, "steel"),
             (.466, .531, "chrome"), (.454, .478, "steel"), (.393, .416, "oxide"), (.392, 0, "oxide")])
    spindle([(-.593, 0, "chrome"), (-.593, .135, "steel"), (-.486, .231, "steel"),
             (-.406, .246, "steel"), (.406, .246, "steel"), (.486, .231, "steel"),
             (.593, .135, "chrome"), (.593, 0, "chrome")], 20)
    for s in (-1, 1):
        for j in range(7):
            theta = tau*j/7
            y, z = radius*.342*cos(theta), radius*.342*sin(theta)
            pin = add(center, (s*width*.409, y, z))
            tube(wheel, p["chrome"], [pin, add(pin, (s*.014, 0, 0))], .014, 6)


NOSE_KNUCKLE = (0., .513, NOSE_Z)
TOE_JOINT = _hinge((HINGE[0]-6*GO+.023, RISE-.047, ENTRY_Z), 88., .11, .33)


def _trunnion(s):
    return s*1.538, 1.061, 1.289


def _animation():
    # The imported rest pose has the stair down and all five tyres on the
    # apron. Steps apply in aircraft space, working from each tip to the root.
    def group(parts, steps):
        row = dict(parts=parts, steps=steps)
        if parts[0] in MOVING_BOXES:
            row["boxes"] = MOVING_BOXES[parts[0]]
        return row

    slide = _shift((STAIR_DISPLACEMENT, 0, 0), .41, .829)
    fold = [_hinge(STAIR_AXIS, -133., .245, .829), slide]
    door = [group(["EntryStairs"], fold), group(["EntryGuide"], [slide]),
            group(["EntryToe"], [TOE_JOINT, *fold]),
            group(["EntryTray"], [LOWER_DOOR]), group(["EntryCanopy"], [UPPER_DOOR])]
    for i in range(1, 5):
        door.append(group(["EntryRail%d" % i], [_shift((0, -.153*i, 0), 0., .264), *fold]))

    # Turn the fork around its vertical steering pin and fold the tyre flat.
    # The two angles sum to 90 degrees, leaving the axle vertical in the well.
    swing = _hinge(NOSE_AXIS, 47., .355, .778, AXIS_X)
    compress = _shift((0, .250, .112), .206, .595)
    gear = [group(["NoseLeg"], [swing]), group(["NoseSlide"], [compress, swing]),
            group(["NoseFork", "NoseWheel"], [
                _hinge(NOSE_KNUCKLE, 90., .007, .217, AXIS_Y),
                _hinge(NOSE_KNUCKLE, 43., .219, .594, AXIS_X), compress, swing])]
    for s, name in SIDES:
        axis = _trunnion(s)
        # The second hinge first keeps the outer leaves level, then the
        # third folds down to clear the tyres without touching the apron.
        def cycle(x, angle, start=.0, finish=.204, reverse=.855, stop=1.):
            at = _fold_axis(s, x)
            return [_hinge(at, angle*s, start, finish), _hinge(at, -angle*s, reverse, stop)]
        inner = cycle(.26, -83.)
        middle = [*cycle(.856, 83.), *cycle(.856, 51., .095, .305, .783, .932), *inner]
        gear.extend((
            group(["NoseDoor"+name], [_nose_lid(s)]),
            group(["StrutDoor"+name], [_main_lid(s)]),
            group(["KeelDoor"+name], inner),
            group(["BayDoor"+name], middle),
            group(["BayLip"+name], [*cycle(1.285, -140., .095, .305, .783, .932), *middle]),
        ))
        # The upper trunnion is both raked and offset inboard. Bring the
        # wheels forward before swinging them into the belly fairing.
        strut = [_hinge(axis, 14., .237, .572, AXIS_X), _hinge(axis, -s*90., .30, .764)]
        lift = [_shift((0, .21, 0), .045, .285), _shift((0, -.21, 0), .549, .758)]
        gear.append(group(["MainLeg"+name], strut))
        gear.append(group(["Axle"+name, "MainWheel"+name+"Inner", "MainWheel"+name+"Outer"],
                          [*lift, *strut]))
    return {"door": door, "gear": gear}


MOTION = _animation()


def _gear(m, p):
    nose = m.part("NoseLeg", NOSE_AXIS)
    slide = m.part("NoseSlide", NOSE_KNUCKLE)
    fork = m.part("NoseFork", NOSE_KNUCKLE)
    _tyre(m, p, "NoseWheel", NOSE_HUB, .155)
    tube(nose, p["oxide"], [NOSE_AXIS, (0, .775, -5.817)], .058, 12)
    tube(nose, p["steel"], [(-.208, 1.007, -5.717), (.208, 1.007, -5.717)], .051, 12)
    tube(slide, p["chrome"], [(0, .788, -5.811), NOSE_KNUCKLE], .034, 12)
    tube(fork, p["steel"], [(-.121, .246, NOSE_Z), (.121, .246, NOSE_Z)], .028, 12)
    rounded_box(fork, p["steel"], NOSE_KNUCKLE, (.221, .057, .080), .018)
    for s, suffix in SIDES:
        tube(fork, p["steel"], [(s*.1, .513, NOSE_Z), (s*.103, .413, -5.978),
                                (s*.103, .245, NOSE_Z)], .022, 10)
        # Drag links and taxi lights articulate with the upper strut.
        tube(nose, p["steel"], [(s*.15, 1.007, -5.717), (s*.15, .832, -5.75),
                                (s*.145, .773, -5.788), (0, .773, -5.788)], .018, 9)
        rounded_box(nose, p["oxide"], (s*.200, .766, -5.744), (.122, .117, .109), .029)
        ellipsoid(nose, p["lamp"], (s*.200, .767, -5.798), (.051, .05, .028), 14, 8)

        x = s*TRACK
        hub = (x, .321, GEAR_Z)
        for i in (-1, 1):
            at = add(hub, (i*.12, 0, 0))
            tag = suffix+("Inner" if i*s < 0 else "Outer")
            if s == -1 and i == -1:
                _tyre(m, p, "MainWheelLOuter", at, .207)
            else:
                m.instance("MainWheel"+tag, "MainWheelLOuter", at)
        upper = _trunnion(s)
        leg = m.part("MainLeg"+suffix, upper)
        axle = m.part("Axle"+suffix, hub)
        slider, elbow = (x, .739, 1.258), (x, .443, 1.258)
        tube(leg, p["oxide"], [upper, (s*1.628, 1.012, 1.267),
                               (s*1.739, .85, 1.258), slider], .055, 12)
        tube(leg, p["steel"], [(upper[0], upper[1], 1.202), (upper[0], upper[1], 1.43)], .061, 12)
        tube(axle, p["chrome"], [(x, .768, 1.258), elbow], .049, 12)
        axle.beam(p["steel"], elbow, hub, .027, .09)
        tube(axle, p["steel"], [(x-.242, .321, GEAR_Z), (x+.242, .321, GEAR_Z)], .038, 12)
        tube(leg, p["oxide"], [(upper[0], upper[1], 1.412), (s*1.655, .973, 1.382), slider], .032, 10)
        tube(axle, p["steel"], [(x, .709, 1.258), (x, .574, 1.186), elbow], .024, 10)
        for part, at, r in ((axle, elbow, .06), (leg, slider, .048), (axle, (x, .574, 1.186), .03)):
            tube(part, p["oxide"], [add(at, (-.075, 0, 0)), add(at, (.075, 0, 0))], r, 12)
        tube(axle, p["gasket"], [(x+s*.056, .686, 1.248), (x+s*.078, .562, 1.209),
                                (x+s*.076, .46, 1.225), (x, .434, 1.308),
                                (x, .418, 1.506), (x, .372, 1.653)], .007, 8)


def _leather(m, material, center, front, levels, power=3.45, count=20, cupping=0.):
    """Loft upholstered sections. Returns a guide on the face for piping and quilting."""
    x0, y0, z0 = center
    curve = Profile(levels)
    widest = max(row[1] for row in levels)

    def point(y, u, v):
        w, d, z = curve(y)
        return x0+w*u, y0+y, z0+front*(z+v*d+cupping*(u*w/widest)**2)

    def on_surface(y, u):
        return point(y, u, (1-abs(u)**power)**(1/power))

    directions = list(_oval_ring(1, 1, power, count))
    rings = [[point(y, u, v) for u, v in directions] for y in curve.z]
    ns = []
    for i, row in enumerate(rings):
        radial = []
        for j, vertex in enumerate(row):
            a = sub(row[(j+1)%count], row[j-1])
            b = sub(rings[min(i+1, len(rings)-1)][j], rings[max(0, i-1)][j])
            n = mul(unit(cross(b, a)), front)
            if i == 0 or i == len(rings)-1:
                n = (0, -1 if i == 0 else 1, 0)
            radial.append(n)
        ns.append(radial)
    _sheet(m, material, [q+q[:1] for q in rings], normals=[q+q[:1] for q in ns])
    for i, sign in ((0, -1), (-1, 1)):
        cap = point(curve.z[i], 0, 0)
        for j in range(count):
            _face(m, material, (cap, rings[i][j-1], rings[i][j]), (0, sign, 0))
    return on_surface


def _armchair(m, p, name, center, front):
    chair = m.part(name, center)
    x, y, z = center

    def spot(dx, dy, dz):
        return x+dx, y+dy, z+front*dz

    # Swivel pedestal, floating veneer shell and inset seat pan.
    chair.cyl(p["oxide"], spot(0, .134, -.03), .108, .268, 16)
    chair.cyl(p["gold"], spot(0, .013, -.03), .127, .023, 16)
    chair.cyl(p["gold"], spot(0, .235, -.03), .157, .044, 16)
    rounded_box(chair, p["wood"], spot(0, .278, -.022), (.515, .124, .52), .048)
    _leather(chair, p["honey"], center, front, [
        (.280, .197, .214, .03), (.308, .239, .268, .03), (.375, .254, .290, .03),
        (.433, .253, .282, .042), (.455, .232, .255, .052)], 3.64)
    _leather(chair, p["leather"], center, front, [
        (.372, .228, .226, .04), (.404, .247, .277, .045), (.446, .241, .272, .056),
        (.471, .181, .229, .071), (.476, .09, .166, .076)], 3.50)
    # A backshell visible from the vestibule, with curved wings cupping the lumbar panel.
    back = _leather(chair, p["honey"], center, front, [
        (.266, .152, .061, -.214), (.302, .216, .092, -.215),
        (.451, .261, .106, -.249), (.646, .276, .099, -.292),
        (.919, .282, .096, -.338), (1.042, .261, .087, -.351),
        (1.104, .224, .073, -.357), (1.118, .168, .061, -.361)], 3.46, 24, .061)
    insert = _leather(chair, p["leather"], center, front, [
        (.411, .175, .058, -.173), (.486, .234, .096, -.168), (.561, .233, .102, -.183),
        (.671, .212, .079, -.216), (.82, .203, .071, -.241),
        (.955, .227, .066, -.272), (1.026, .204, .054, -.283),
        (1.056, .117, .038, -.300)], 3.71, 20, .068)
    for sign in (-1, 1):
        tube(chair, p["welt"], [back(t, .87*sign) for t in (.439, .55, .646, .836, .919, 1.042, 1.097)],
             .0043, 5)
    # Half diamonds are clipped at the bolster, so the seam follows the actual pad relief.
    for sign in (-1, 1):
        for j in range(-2, 3):
            limits = sorted([.785+(end-j*.552)*.144 for end in (-.79, .79)])
            y0, y1 = max(.606, limits[0]), min(.968, limits[1])
            rows = []
            for t in samples(y0, y1, .035):
                u = sign*((t-.785)/.144+j*.552)
                rows.append([add(insert(t, u+d), (0, 0, front*.0033)) for d in (-.007, .007)])
            _sheet(chair, p["sand"], rows, (0, 0, front))
    for sign in (-1, 1):
        tube(chair, p["chrome"], [spot(sign*.096, 1.028, -.323), spot(sign*.096, 1.158, -.337)], .018, 8)
    _leather(chair, p["leather"], center, front, [
        (1.065, .142, .052, -.288), (1.084, .193, .089, -.285),
        (1.137, .212, .102, -.288), (1.239, .211, .093, -.302),
        (1.273, .191, .078, -.305), (1.287, .153, .05, -.302)], 3.15, 20, .038)
    welt = [spot(u, 1.232, -.301+v+.037*(u/.214)**2) for u, v in _oval_ring(.212, .096, 3.15, 20)]
    tube(chair, p["honey"], welt, .0037, 5, True)
    for side in (-1, 1):
        dx = side*.283
        rounded_box(chair, p["wood"], spot(dx, .442, -.041), (.067, .313, .379), .028)
        rounded_box(chair, p["gold"], spot(dx, .597, -.018), (.076, .024, .509), .01)
        rounded_box(chair, p["leather"], spot(dx, .648, -.006), (.086, .091, .527), .033)
        chair.box(p["gold"], spot(dx, .624, .252), (.046, .022, .019))
        # Unfastened belts and two complementary parts of the clasp.
        rows = []
        for fx, fy, fz in ((.236, .445, -.076), (.181, .467, -.037),
                           (.128, .478, -.01), (.085, .483, .049)):
            rows.append([spot((fx+r*.018)*side, fy, fz+r*.025) for r in (-1, 1)])
        _sheet(chair, p["strap"], rows, (0, 1, 0))
        chair.box(p["chrome"], spot(.074*side, .485, .053), (.062, .013, .054), 32*side*front)
    chair.box(p["oxide"], spot(.074, .492, .053), (.042, .009, .036), 32*front)


def _seating(m, p):
    for i, z in enumerate(BAYS):
        for j, direction in enumerate((1, -1)):
            for k, s in enumerate((-1, 1)):
                center = (s*.731, FLOOR, z-.892*direction)
                name = "CabinSeat%02d" % (4*i+2*j+k+1)
                if i == 0 and k == 0:
                    _armchair(m, p, name, center, direction)
                else:
                    m.instance(name, "CabinSeat%02d" % (2*j+1), center)


def _table(m, p, s, z):
    # Half leaves and the flush hinge along the table centreline.
    x = s*.774
    for j in (-1, 1):
        at = (x+j*.151, 1.824, z)
        rounded_box(m, p["gold"], add(at, (0, -.025, 0)), (.302, .037, .673), .017)
        rounded_box(m, p["wood"], at, (.299, .029, .668), .014)
        rounded_box(m, p["burl"], add(at, (0, .012, 0)), (.278, .008, .641), .004)
        m.beam(p["oxide"], (s*1.069, 1.506, z+j*.186), (s*.806, 1.786, z+j*.186), .028)
        m.beam(p["gold"], (s*.981, 1.599, z+j*.186), (s*.824, 1.766, z+j*.186), .032)
        slot = (s*.926, 1.842, z+j*.209)
        m.cyl(p["chrome"], slot, .061, .006, 22)
        m.cyl(p["strap"], add(slot, (0, .002, 0)), .053, .005, 22)
    tube(m, p["gold"], [(x, 1.838, z-.309), (x, 1.838, z+.309)], .004, 6)


def _cup(m, p, x, y, z):
    m.cyl(p["pearl"], (x, y+.005, z), .079, .013, 22)
    m.cyl(p["pearl"], (x, y+.052, z), .034, .082, 24, .051)
    m.cyl(p["gold"], (x, y+.092, z), .0515, .004, 24)
    m.cyl(p["welt"], (x, y+.094, z), .046, .004, 24)
    tube(m, p["pearl"], [(x+.05+.023*cos(t), y+.055+.024*sin(t), z)
                         for t in _steps(-1.92, 1.78, 8)], .007, 6)


def _wall(m, p, z, width, material="wood"):
    w, y, bottom, top = _section(z)
    path = [(0, FLOOR)]
    start = asin((FLOOR-y)/(y-bottom+TRIM))
    ring = [_skin(1, z, a, TRIM+.035)[:2] for a in _steps(start, pi/2, 27)]
    path.extend(ring)
    path.extend([(-x, py) for x, py in ring[-2::-1]])
    m.profile(p[material], path, z-width*.5, z+width*.5)


def _cabinet(m, p, side, z, length):
    x = side*.785
    m.box(p["gasket"], (side*.72, 1.139, z), (.173, .118, length-.061))
    m.box(p["light"], (side*.631, 1.165, z), (.012, .012, length-.132))
    rounded_box(m, p["wood"], (x, 1.58, z), (.383, .808, length), .048)
    m.box(p["gasket"], (side*.611, 1.607, z), (.045, .736, length-.083))
    for j in range(3):
        at = (side*.58, 1.359+.242*j, z)
        rounded_box(m, p["burl"], at, (.036, .233, length-.092), .017)
        m.box(p["gold"], add(at, (-side*.023, .034, 0)), (.011, .018, .157))
    rounded_box(m, p["gold"], (x, 1.993, z), (.476, .025, length+.025), .01)
    rounded_box(m, p["linen"], (x, 2.01, z), (.477, .034, length+.026), .015)


def _vestibule(m, p):
    # Galley and lit hospitality shelf directly opposite the open door.
    _cabinet(m, p, 1, ENTRY_Z, .979)
    rounded_box(m, p["wood"], (.902, 2.312, ENTRY_Z), (.071, .623, .934), .032)
    m.box(p["strap"], (.859, 2.317, ENTRY_Z), (.019, .527, .81))
    rounded_box(m, p["burl"], (.788, 2.596, ENTRY_Z), (.274, .062, .951), .022)
    m.box(p["light"], (.736, 2.561, ENTRY_Z), (.049, .008, .804))
    rounded_box(m, p["slate"], (.713, 2.048, ENTRY_Z-.169), (.226, .031, .387), .014)
    for i in (-1, 1):
        _cup(m, p, .713, 2.064, ENTRY_Z-.171+i*.09)
    _lathe(m, (.733, 2.024, ENTRY_Z+.205), (0, 1, 0), [
        (0, 0, p["chrome"]), (.002, .065, p["chrome"]), (.101, .081, p["chrome"]),
        (.171, .076, p["steel"]), (.209, .047, p["oxide"]), (.235, .043, p["chrome"]),
        (.252, .051, p["chrome"]), (.261, 0, None)], 24)
    tube(m, p["welt"], [(.735, 2.215, ENTRY_Z+.245), (.735, 2.207, ENTRY_Z+.316),
                        (.735, 2.113, ENTRY_Z+.336), (.735, 2.077, ENTRY_Z+.267)], .013, 7)
    for s in (-1, 1):
        # Paired arches between the flight deck, vestibule and guest cabin.
        for z, half in ((-4.771, .283), (-3.384, .471)):
            ring = [_skin(s, z, a, -.063)[:2] for a in _steps(-.84, 1.289, 22)]
            outline = [(half*s, FLOOR), *ring, (.149*s, 3.011), (s*(half-.081), 2.798), (s*half, 2.651)]
            m.profile(p["wood"], outline, z-.047, z+.047)
            for dz in (-.047, .047):
                reveal = [(x, y, z+dz) for x, y in outline[-3:]+outline[:1]]
                tube(m, p["gold"], reveal, .011, 8)
            m.box(p["light"], (s*(half+.064), 2.19, z+.051), (.019, .637, .009))
        rounded_box(m, p["leather"], (s*.719, 2.076, -3.321), (.327, 1.18, .055), .026)
        m.box(p["gold"], (s*.723, 1.701, -3.287), (.301, .012, .012))
        m.box(p["gold"], (s*.723, 2.46, -3.287), (.301, .012, .012))
    # A short threshold bridge over the aluminium lip.
    m.box(p["gold"], (-.808, 1.085, ENTRY_Z), (.048, .012, .939))


def _cabin(m, p):
    # Narrowing cockpit sole runs between the wheel well and pressure floor.
    m.prism(p["dark"], [(-.778, -4.675), (-.568, -6.732), (.568, -6.732),
                         (.778, -4.675)], FLOOR-.028, FLOOR)
    m.box(p["carpet"], (0, FLOOR-.014, -.795), (1.586, .028, 7.766))
    for s in (-1, 1):
        m.box(p["weave"], (s*.345, FLOOR+.002, -.855), (.056, .005, 7.583))
        m.box(p["gold"], (s*.31, FLOOR+.005, -.855), (.008, .005, 7.583))
        for i in range(24):
            z = -4.55+.319*i
            m.beam(p["weave"], (0, FLOOR+.004, z), (.295*s, FLOOR+.004, z+.097), .011, .005)
        # A low continuous cupboard against the rounded sidewall.
        def strip(a, b, depth, key):
            grid = [[_skin(s, z, t, depth) for t in samples(a, b, .053)] for z in (-3.31, 2.967)]
            ns = [[_normal(s, z, t, TRIM) for t in samples(a, b, .053)] for z in (-3.31, 2.967)]
            _sheet(m, p[key], grid, normals=ns)

        for a, b, depth, key in ((-.641, -.174, -.088, "wood"), (-.174, -.065, -.109, "burl"),
                                 (.653, .75, -.098, "sand"), (.75, .862, -.127, "wood"),
                                 (.862, .887, -.114, "light"), (.887, .971, -.087, "leather"),
                                 (1.009, 1.271, -.101, "linen"), (1.294, pi/2, -.09, "leather"),
                                 (1.27, 1.292, -.087, "light")):
            strip(a, b, depth, key)
        for t, r, depth, mat in ((-.068, .013, -.104, "gold"), (.642, .012, -.082, "gold"),
                                 (.752, .028, -.104, "gold"), (.859, .016, -.115, "burl"),
                                 (1.004, .011, -.09, "gold"), (1.297, .011, -.087, "gold")):
            tube(m, p[mat], [_skin(s, z, t, depth) for z in (-3.334, 2.937)], r, 9)
        for z in PORTS:
            for delta in (-.106, .106):
                at = _skin(s, z+delta, 1.13, -.102)
                radial = (s*cos(1.13), sin(1.13), 0)
                tube(m, p["gold"], [add(at, mul(radial, .018)), add(at, mul(radial, -.012))], .053, 16)
                tube(m, p["light" if delta < 0 else "oxide"],
                     [at, add(at, mul(radial, -.015))], .038, 14)
            # Window blind grip, seat-side controls and slim panel breaks.
            rounded_box(m, p["sand"], _skin(s, z, .487, -.068), (.036, .048, .205), .017)
            at = _skin(s, z-.304, .134, -.093)
            rounded_box(m, p["gold"], at, (.023, .204, .052), .01)
            for k in (-1, 0, 1):
                m.box(p["light" if k == 1 else "slate"], add(at, (-.014*s, .051*k, 0)), (.01, .029, .028))
            path = [_skin(s, z+.49, a, -.079) for a in _steps(-.061, .652, 12)]
            tube(m, p["sand"], path, .005, 5)
        for z in BAYS:
            _table(m, p, s, z)
    _wall(m, p, 3.038, .132)
    rounded_box(m, p["gold"], (0, 2.003, 2.948), (.938, 1.837, .061), .029)
    rounded_box(m, p["wood"], (0, 2.003, 2.919), (.905, 1.807, .054), .026)
    rounded_box(m, p["burl"], (0, 2.104, 2.895), (.748, 1.39, .037), .018)
    rounded_box(m, p["blue"], (0, 2.104, 2.88), (.705, 1.352, .023), .011)
    _swift(m, p, lambda a, b: (-a*.43, 2.32+b*.43, 2.864), (0, 0, -1))
    for x in (-.558, .558):
        m.box(p["gold"], (x, 2.162, 2.952), (.058, .053, .041))
        m.box(p["light"], (x, 2.169, 2.929), (.039, 1.236, .013))
    m.box(p["chrome"], (.322, 1.919, 2.845), (.047, .165, .043))
    m.box(p["gold"], (.276, 1.945, 2.816), (.15, .034, .043))
    # A couple of personal effects on different leaves of the tables.
    _cup(m, p, -.687, 1.845, -1.667)
    rounded_box(m, p["honey"], (.765, 1.856, 1.39), (.267, .024, .376), .009, -13)
    m.box(p["linen"], (.765, 1.871, 1.39), (.259, .01, .368), -13)
    m.box(p["blue"], (.765, 1.881, 1.39), (.267, .01, .376), -13)
    _seating(m, p)
    _vestibule(m, p)


def _screen(m, p, x, nav):
    y = 1.929
    z = -6.122
    rounded_box(m, p["frame"], (x, y, z), (.346, .315, .064), .019)
    m.box(p["display"], (x, y, z+.033), (.303, .252, .012))
    for side in (-1, 1):
        for i in range(5):
            m.box(p["oxide"], (x+side*.162, y-.103+i*.05, z+.035), (.016, .022, .007))

    def patch(dx, dy, w, h, key, depth=.043):
        m.box(p[key], (x+dx, y+dy, z+depth), (w, h, .002))

    def line(key, pts, width=.003, depth=.049):
        for a, b in zip(pts, pts[1:]):
            m.beam(p[key], (x+a[0], y+a[1], z+depth), (x+b[0], y+b[1], z+depth), width, width)

    if nav:
        patch(.0, -.006, .265, .201, "radar")
        _panel(m, p["display"], [(-.132, .093), (-.071, .036), (-.068, -.009), (.031, -.05),
                                 (.022, -.076), (.105, -.056), (.13, -.064), (.13, -.11), (-.132, -.11)],
               lambda a, b: (x+a, y+b, z+.045), (0, 0, 1))
        for r in (.078, .141):
            line("pixel", [(r*cos(t), -.08+r*sin(t)) for t in _steps(.45, 2.69, 16)], .0017)
        route = [(-.083, -.074), (-.045, -.06), (.02, -.012), (.011, .045), (.072, .085)]
        line("route", route, .0043, .054)
        for dx, dy in route:
            patch(dx, dy, .008, .007, "pixel", .058)
    else:
        patch(0, .051, .19, .095, "sky")
        patch(0, -.045, .19, .097, "earth")
        for i in range(-4, 5):
            patch(0, .021*i, .044 if i%2 else .081, .002, "pixel", .046)
        line("light", [(-.063, 0), (-.022, 0), (0, .013), (.022, 0), (.063, 0)], .005)
        for s in (-1, 1):
            patch(.115*s, -.001, .032, .207, "dark")
            for j in range(11):
                patch(.116*s, -.085+.017*j, .021 if j%2 else .01, .0025, "pixel", .047)
            patch(.116*s, .02*s, .038, .018, "green", .049)
    for i in range(9):
        patch(-.121+.03*i, .113, .018, .006, "pixel" if i%3 else "green")
        patch(-.121+.03*i, -.117, .011, .004, "sky")


def _flight_deck(m, p):
    # Facing instrument panel ends below the sight line of either pilot.
    m.box(p["dark"], (0, 1.533, -6.667), (1.15, .81, .432))
    m.profile(p["dark"], [(-.631, 1.117), (.631, 1.117), (.858, 1.695), (.881, 1.893),
                          (.795, 2.114), (-.795, 2.114), (-.881, 1.893), (-.858, 1.695)], -6.511, -6.154)
    rounded_box(m, p["frame"], (0., 2.119, -6.257), (1.66, .072, .462), .031)
    rounded_box(m, p["dark"], (0., 2.197, -6.188), (.749, .103, .325), .029)
    m.box(p["frame"], (0, 2.196, -6.018), (.728, .093, .032))
    for i in range(9):
        x = -.308+i*.077
        if i%2 == 0:
            at = (x, 2.193, -6.011)
            tube(m, p["steel"], [at, add(at, (0, 0, .046))], .025, 12)
            tube(m, p["gasket"], [at, add(at, (0, 0, .048))], .019, 12)
        else:
            m.box(p["radar"], (x, 2.205, -6.0), (.064, .034, .006))
            for j in (-1, 0, 1):
                m.box(p["pixel"], (x+j*.014, 2.207, -5.994), (.009, .021, .004))
    rounded_box(m, p["dark"], (0, 1.374, -5.733), (.365, .582, .936), .031)
    m.box(p["frame"], (0, 1.668, -5.711), (.324, .017, .85))
    for s in (-1, 1):
        _screen(m, p, .554*s, False)
        _screen(m, p, .188*s, True)
        x = s*.464
        at = (x, 1.386, -5.447)
        m.box(p["gasket"], (x, 1.255, -5.449), (.322, .347, .376))
        rounded_box(m, p["dark"], at, (.549, .156, .518), .068)
        rounded_box(m, p["weave"], (x, 1.485, -5.439), (.476, .09, .472), .037)
        _leather(m, p["dark"], (x, FLOOR, -5.138), -1, [
            (.274, .214, .059, .038), (.454, .267, .106, .046), (.77, .237, .099, .016),
            (1.023, .245, .089, -.021), (1.124, .208, .068, -.035)], 3.23)
        rounded_box(m, p["weave"], (x, 2.257, -5.079), (.344, .224, .155), .063)
        for j in (-1, 1):
            tube(m, p["strap"], [(x+j*.141, 2.163, -5.089), (x+j*.141, 2.147, -5.199),
                                (x+j*.174, 1.79, -5.255), (x+j*.201, 1.52, -5.31)], .019, 6)
        # Yokes, thumb controls, pedals, power levers and annunciators.
        tube(m, p["oxide"], [(x, 1.291, -5.996), (x, 1.541, -5.917), (x, 1.792, -5.83)], .036, 12)
        rounded_box(m, p["frame"], (x, 1.787, -5.824), (.158, .124, .114), .034)
        m.box(p["chrome"], (x, 1.789, -5.764), (.043, .016, .011))
        for j in (-1, 1):
            tube(m, p["gasket"], [(x+j*.046, 1.779, -5.815), (x+j*.132, 1.762, -5.825),
                                  (x+j*.154, 1.791, -5.835), (x+j*.164, 1.911, -5.843)], .026, 9)
            ellipsoid(m, p["red"], (x+j*.164, 1.916, -5.843), (.017, .016, .019), 8, 4)
            m.box(p["oxide"], (x+j*.099, 1.226, -6.094), (.134, .111, .049))
        m.box(p["oxide"], (.044*s, 1.68, -5.702), (.057, .018, .299))
        m.box(p["shade"], (.044*s, 1.691, -5.702), (.027, .01, .255))
        m.beam(p["chrome"], (.044*s, 1.689, -5.709), (.044*s, 1.842, -5.752), .021)
        rounded_box(m, p["frame"], (.051*s, 1.837, -5.758), (.092, .058, .078), .018)
        for i in range(7):
            m.box(p["steel" if i else "red"], (s*.127, 1.686, -5.884+.064*i), (.038, .029, .032))
        for j in range(6):
            m.box(p["pixel" if j%3 else "green"], (s*(.244+.087*j), 1.692, -6.147), (.043, .023, .021))
    rounded_box(m, p["dark"], (0, 2.799, -5.683), (.431, .141, .49), .025)
    for i in range(5):
        for j in (-1, 0, 1):
            m.box(p["oxide" if i%3 else "pixel"], (.094*j, 2.717, -5.803+.071*i), (.048, .027, .031))


def build(m):
    p = _materials(m)
    _body(m, p)
    _surfaces(m, p)
    _engines(m, p)
    _gear(m, p)
    _stairs(m, p)
    _cabin(m, p)
    _flight_deck(m, p)
