"""Aster SJ90, an original Luma Pacific regional jet. Nose is -Z, in metres."""
from functools import lru_cache
from math import cos, pi, sin, sqrt, tau

from PIL import ImageFont

from architecture.geometry import polygon
from vehicles.geometry import Profile, add, clamp, cross, divisions, dot, lerp, mul, samples, smooth, sub, unit
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Aster SJ90"
CATEGORY = "Самолёты"
ROLE = "Региональный суперджет"
SEATS = 92
DETAIL_VIEW = ((.24, 4.93, -10.86), (-.12, 4.58, -13.13))

NOSE_Z, MAIN_Z = -10.81, 1.57
NOSE_RADIUS, MAIN_RADIUS = .379, .593
MAIN_TRACK = 2.26
GROUND_CONTACTS = [(-.159, 0, NOSE_Z), (.159, 0, NOSE_Z)] + [
    (side*(MAIN_TRACK+offset), 0, MAIN_Z) for side in (-1, 1) for offset in (-.208, .208)
]
COLLIDERS = [
    ((0, 3.93, -14.05), (1.55, 1.82, 1.70), 0),
    ((0, 4.04, -11.94), (2.66, 2.72, 2.78), 0),
    ((0, 4.02, -.89), (3.29, 3.28, 19.42), 0),
    ((0, 4.18, 10.37), (2.67, 2.56, 3.12), 0),
    ((0, 4.39, 13.09), (1.42, 1.35, 2.31), 0),
    ((0, 6.77, 11.55), (.42, 2.65, 2.79), 0),
    ((0, 8.53, 12.52), (.25, .79, 1.45), 0),
    ((0, .45, NOSE_Z), (.53, .9, .71), 0),
    ((0, 1.5, NOSE_Z+.08), (.28, 1.39, .38), 0),
]
for _side in (-1, 1):
    COLLIDERS.extend((
        ((_side*3.86, 2.98, .51), (4.39, .43, 4.73), -18*_side),
        ((_side*8.15, 3.35, 1.48), (4.65, .34, 3.11), -18*_side),
        ((_side*11.91, 3.70, 2.37), (3.13, .22, 1.51), -20*_side),
        ((_side*3.26, 4.84, 12.84), (3.04, .26, 1.69), -25*_side),
        ((_side*4.12, 1.64, -1.96), (1.93, 1.99, 3.94), 0),
        ((_side*MAIN_TRACK, .57, MAIN_Z), (.74, 1.14, 1.09), 0),
        ((_side*MAIN_TRACK, 1.83, MAIN_Z+.11), (.39, 1.55, .46), 0),
    ))

FUSELAGE = Profile([
    (-15.13, 0., 3.84, 0.), (-15.056, .305, 3.855, .285),
    (-14.86, .584, 3.892, .532), (-14.52, .872, 3.94, .812),
    (-14.03, 1.133, 3.981, 1.096), (-13.33, 1.378, 4.006, 1.323),
    (-12.52, 1.560, 4.027, 1.528), (-11.58, 1.669, 4.027, 1.665),
    (-10.40, 1.729, 4.023, 1.732), (-9.76, 1.746, 4.025, 1.747),
    (8.35, 1.746, 4.025, 1.747), (9.22, 1.711, 4.057, 1.701),
    (10.40, 1.603, 4.108, 1.564), (11.57, 1.402, 4.172, 1.342),
    (12.57, 1.160, 4.256, 1.086), (13.48, .860, 4.348, .810),
    (14.23, .548, 4.409, .516), (14.78, .299, 4.446, .299),
    (15.08, .177, 4.459, .182), (15.234, .132, 4.462, .133),
])
ROW_Z = tuple(-7.91 + .913*row for row in range(18))
PORT_SPANS = tuple((round(z-.316, 7), round(z+.316, 7)) for z in ROW_Z)
SIDE_LOW, SIDE_HIGH = .105, .558
COCKPIT_START, COCKPIT_END = -14.39, -10.59
PANES = (14, 14, 11)
WINDSCREEN_BOTTOM = ((-14.025, pi/2), (-13.587, .699), (-12.267, .493), (-11.388, .505))
WINDSCREEN_TOP = ((-12.698, pi/2), (-12.561, 1.064), (-11.810, .935), (-11.112, .804))
FRAME_STEPS = 14
NOSE_BAY = (lerp(WINDSCREEN_BOTTOM[2][0], WINDSCREEN_BOTTOM[3][0], 9/11), -10.07)
BAY_ANGLE = -1.214
CABIN_FRONT, CABIN_REAR = -10.314, 8.965
FLOOR = 3.535
ENGINE_X, ENGINE_Y, FAN_Z = 4.12, 1.64, -3.64


def _materials(m):
    materials = {
        "ivory": ("Warm white fuselage enamel", "#e8e8dc", .32, .12),
        "bay": ("Luma Pacific deep tide enamel", "#173e58", .32, .14),
        "petrol": ("Luma Pacific lagoon enamel", "#257889", .36, .12),
        "aqua": ("Luma Pacific sea glass paint", "#5db9b5", .38, .08),
        "yellow": ("Warm sand pinstripe", "#edb670", .45, .04),
        "white": ("Pale fleet markings", "#edf1e8", .46, .06),
        "panel": ("Warm grey composite flight surfaces", "#b0b7b2", .46, .19),
        "flap": ("Flap and elevator enamel", "#c2cac4", .42, .16),
        "seam": ("Grey recessed panel lines", "#687979", .64, .06),
        "darkline": ("Dark blue hardware seams", "#244653", .56, .10),
        "joint": ("Satin blue gasket and windshield mask", "#202c36", .47, .12),
        "glass": ("Laminated flight deck windscreens", "#608896", .115, .20, 0., .26),
        "port": ("Blue grey cabin glazing", "#6e98aa", .13, .14, 0., .30),
        "brightmetal": ("Brushed aluminium intake lips", "#b3c2c1", .24, .71),
        "titanium": ("Machined struts and rolled titanium edges", "#a6ada5", .29, .62),
        "steel": ("Machined steel and wheel rims", "#788887", .38, .61),
        "alloy": ("Satin fan blade alloy", "#788890", .32, .61),
        "hot": ("Heat coloured nozzle and brake rings", "#786f65", .42, .52),
        "duct": ("Dark engine acoustic lining", "#354249", .67, .22),
        "black": ("Composite equipment and wheel wells", "#273036", .61, .11),
        "rubber": ("Aircraft tyre tread", "#242829", .86, .0),
        "sidewall": ("Satiny moulded tyre sidewall", "#383c3c", .7, .02),
        "interior": ("Warm interior composite", "#c5c6b3", .67, .0, .11),
        "trim": ("Smoked grey interior trim", "#637275", .57, .0, .09),
        "carpet": ("Cabin floor textile", "#4d6265", .93, .0, .10),
        "runner": ("Dusky blue aisle runner", "#41585e", .89, .0, .10),
        "seat": ("Pacific blue seat cloth", "#477486", .81, .0, .15),
        "seat_shell": ("Moulded dark seat shell", "#344953", .58, .0, .09),
        "fabric": ("Headrest linen and stitched edge", "#c3d0c6", .89, .0, .18),
        "leather": ("Flight deck charcoal upholstery", "#44494b", .84, .0, .11),
        "orange": ("Oxide red handles and tags", "#bb674d", .56, .04, .14),
        "soft": ("Cabin cove and readable legends", "#e8dab7", .44, .0, .77),
        "screen": ("Flight display dark glass", "#172b39", .29, .09, .28),
        "blue": ("Flight display sky blue", "#4f93b8", .45, .0, .68),
        "ochre": ("Flight display warm orange", "#be8056", .48, .0, .58),
        "mint": ("Flight display mint route", "#79ceb0", .42, .0, .83),
        "nav_l": ("Port red navigation light", "#fa302c", .27, .01, 1.),
        "nav_r": ("Starboard green navigation light", "#35d9a1", .24, .01, 1.),
        "lamp": ("White apron and strobe lenses", "#f6edd0", .22, .08, 1.),
    }
    return {key: m.mat(*values) for key, values in materials.items()}


def _steps(a, b, count):
    return tuple(lerp(a, b, i/count) for i in range(count+1))


def _mix(a, b, t):
    return tuple(lerp(x, y, t) for x, y in zip(a, b))


def _face(m, mat, points, outward, normals=None, uvs=None):
    keep = [i for i, p in enumerate(points) if dot(sub(p, points[i-1]), sub(p, points[i-1])) > 1e-17]
    if len(keep) < 3:
        return
    a, b, c = (points[i] for i in keep[:3])
    if dot(cross(sub(b, a), sub(c, a)), outward) < 0:
        keep.reverse()
    m._face(mat, [points[i] for i in keep], [uvs[i] for i in keep] if uvs else None,
            [normals[i] for i in keep] if normals else None)


def _sheet(m, mat, rows, facing, normals=None, uvs=None):
    for i, row in enumerate(rows[:-1]):
        for j in range(len(row)-1):
            indices = ((i, j), (i+1, j), (i+1, j+1), (i, j+1))
            points = [rows[a][b] for a, b in indices]
            shading = [normals[a][b] for a, b in indices] if normals else None
            coords = [uvs[a][b] for a, b in indices] if uvs else None
            _face(m, mat, points, shading[0] if shading else facing, shading, coords)


def _ribbon(m, mat, point, normal, path, width, offset, closed=False, step=.08):
    """An inlaid line on a compound surface, with mitred corners."""
    edge = list(path)
    count = len(edge)
    trims = []
    for i, p in enumerate(edge):
        before = edge[i-1] if i or closed else p
        after = edge[(i+1) % count] if closed or i+1 < count else p
        vector = lambda a, b: unit((b[0]-a[0], b[1]-a[1], 0))
        if p == before:
            before = sub(mul((*p, 0), 2), (*after, 0))[:2]
        if p == after:
            after = sub(mul((*p, 0), 2), (*before, 0))[:2]
        a, b = vector(before, p), vector(p, after)
        mitre = unit((-a[1]-b[1], a[0]+b[0], 0))
        reach = width*.5/max(.65, dot(mitre, (-b[1], b[0], 0)))
        trims.append([(p[0]+side*reach*mitre[0], p[1]+side*reach*mitre[1]) for side in (-1, 1)])
    if closed:
        trims.append(trims[0])
        edge.append(edge[0])
    for a, b, lo, hi in zip(trims, trims[1:], edge, edge[1:]):
        span = sqrt((lo[0]-hi[0])**2 + (lo[1]-hi[1])**2)
        coords = [[_mix(left, right, t) for left, right in zip(a, b)] for t in samples(0, 1, step/max(step, span))]
        _sheet(m, mat, [[point(*c, offset) for c in r] for r in coords], (0, 0, 0),
               [[normal(*c) for c in r] for r in coords])


def _decal(m, mat, point, normal, outline, offset, step=.09):
    """Tessellate the fill so a paint mark follows its curved host surface."""
    ring, faces = polygon(outline)
    edge = max(sqrt(sum((a-b)**2 for a, b in zip(p, q))) for p in ring for q in ring)
    n = max(1, int(edge/step)+1)
    for i, j, k in faces:
        a, b, c = ring[i], ring[j], ring[k]
        rows = [[_mix(_mix(a, b, v/n), _mix(a, c, v/n), w/max(1, v)) for w in range(v+1)]
                for v in range(n+1)]
        mapped = [[point(*p, offset) for p in row] for row in rows]
        shading = [[normal(*p) for p in row] for row in rows]
        for v in range(n):
            for w in range(v+1):
                ix = ((v, w), (v+1, w), (v+1, w+1))
                for triangle in (ix, ((v, w), (v+1, w+1), (v, w+1)))[:1+(w<v)]:
                    ns = [shading[r][s] for r, s in triangle]
                    _face(m, mat, [mapped[r][s] for r, s in triangle], ns[0], ns)


@lru_cache(maxsize=24)
def _font(text):
    font = ImageFont.load_default(size=128)
    bounds = font.getbbox(text)
    return font, bounds, 5


def _legend(m, text, color, point, normal, center, width, height, reverse=False, step=.09, offset=.007):
    mat = m.mat(f"Fleet stencil {text} {color}", color, .53)
    font, bounds, pad = _font(text)
    m.lettering[mat] = (text, font, bounds, pad)
    us = samples(0, 1, step/max(step, width))
    vs = _steps(0, 1, 6)
    uv = [[(u, 1-v) for v in vs] for u in us]
    sign = -1 if reverse else 1
    patch = [[(center[0]+width*(u-.5)*sign, center[1]+height*(v-.5)) for v in vs] for u in us]
    _sheet(m, mat, [[point(*q, offset) for q in r] for r in patch], (0, 0, 0),
           [[normal(*q) for q in r] for r in patch], uv)


def _body_point(side, z, t, depth=0.):
    w, y, h = FUSELAGE(z)
    c = cos(t) if abs(abs(t)-pi/2) > 1e-9 else 0.
    return side*(w+depth)*c, y+(h+depth)*sin(t), z


def _body_normal(side, z, t):
    if z <= FUSELAGE.z[0]+.001:
        return 0., 0., -1.
    dz = sub(_body_point(side, z+.004, t), _body_point(side, z-.004, t))
    dt = sub(_body_point(side, z, t+.001), _body_point(side, z, t-.001))
    return mul(unit(cross(dt, dz)), side)


def _tide(z):
    return -.517+.124*smooth(1.0, 7.52, z)+1.08*smooth(8.43, 13.61, z)-.23*smooth(14.20, 15.23, z)


def _sea_glass(z):
    return _tide(z)+.067+.115*smooth(7.7, 11.7, z)*(1-.8*smooth(13.45, 15.23, z))


def _pinstripe(z):
    return _sea_glass(z)+.023


def _side_low(z):
    return max(SIDE_LOW, _pinstripe(z)+.052)


def _side_high(z):
    return max(SIDE_HIGH, _side_low(z)+.17)


def _shell_strip(m, mat, side, zs, low, high, steps, depth=0, inside=False):
    coordinates = [_steps(low(z) if callable(low) else low, high(z) if callable(high) else high, steps) for z in zs]
    rows = [[_body_point(side, z, t, depth) for t in ts] for z, ts in zip(zs, coordinates)]
    normals = [[mul(_body_normal(side, z, t), -1 if inside else 1) for t in ts] for z, ts in zip(zs, coordinates)]
    _sheet(m, mat, rows, (0, 0, 0), normals)


def _angular_patch(m, mat, side, rows, depth=0, inside=False):
    normals = [[mul(_body_normal(side, *q), -1 if inside else 1) for q in row] for row in rows]
    _sheet(m, mat, [[_body_point(side, *q, depth) for q in row] for row in rows], (0, 0, 0), normals)


def _param_ring(n_horizontal, n_vertical):
    us, vs = _steps(-1, 1, n_horizontal), _steps(-1, 1, n_vertical)
    return ([(u, -1.) for u in us[:-1]] + [(1., v) for v in vs[:-1]] +
            [(u, 1.) for u in reversed(us[1:])] + [(-1., v) for v in reversed(vs[1:])])


def _frame_strip(m, mat, side, low, high, lower_depth, upper_depth, inside=False, reveal=False):
    point = lambda q, depth: _body_point(side, *q, depth)
    outer = [point(q, lower_depth) for q in low]
    inner = [point(q, upper_depth) for q in high]
    if reveal:
        middle = point(tuple(sum(q[i] for q in high)/len(high) for i in range(2)), upper_depth)
        edge = [_mix(a, b, .5) for a, b in zip(outer, inner)]
        outer_normals = []
        for i, v in enumerate(edge):
            tangent = sub(edge[(i+1)%len(edge)], edge[i-1])
            n = unit(cross(tangent, sub(inner[i], outer[i])))
            outer_normals.append(n if dot(n, sub(middle, v))>0 else mul(n, -1))
        inner_normals = outer_normals
    else:
        outer_normals, inner_normals = ([mul(_body_normal(side, *q), -1 if inside else 1) for q in ring]
                                        for ring in (low, high))
    for i, pt in enumerate(outer):
        points = (outer[i-1], pt, inner[i], inner[i-1])
        normals = (outer_normals[i-1], outer_normals[i], inner_normals[i], inner_normals[i-1])
        _face(m, mat, points, normals[0], normals)


def _port(m, p, side, zs):
    z0, z1 = zs[0], zs[-1]
    zc, tc = (z0+z1)*.5, .325
    ring = _param_ring(len(zs)-1, FRAME_STEPS)
    zu = _steps(-1, 1, len(zs)-1)
    actual_z = dict(zip(zu, zs))
    outer = [(actual_z[u], lerp(SIDE_LOW, SIDE_HIGH, (v+1)*.5)) for u, v in ring]

    def aperture(w, h):
        rounded = []
        for u, v in ring:
            k = (abs(u)**3.65+abs(v)**3.65)**(-1/3.65)
            rounded.append((zc+u*k*w*(1-.055*v*k), tc+v*k*h))
        return rounded

    cut, rim, pane, liner = (aperture(w, h) for w, h in ((.224, .149), (.215, .142), (.196, .123), (.205, .132)))
    blends = [[_mix(a, b, r) for a, b in zip(outer, cut)] for r in (0., .36, .7, 1.)]
    for a, b in zip(blends, blends[1:]):
        _frame_strip(m, p["ivory"], side, a, b, 0, 0)
    _frame_strip(m, p["seam"], side, cut, rim, 0, -.006)
    _frame_strip(m, p["joint"], side, rim, pane, -.006, -.028, reveal=True)
    _frame_strip(m, p["interior"], side, pane, liner, -.028, -.096, reveal=True)
    for a, b in zip(blends, blends[1:]):
        _frame_strip(m, p["interior"], side, a, b, -.096, -.096, inside=True)
    _frame_strip(m, p["interior"], side, cut, liner, -.096, -.096, inside=True)
    lens = [[_mix((zc, tc), q, r) for q in pane+[pane[0]]] for r in (0., .35, .68, 1.)]
    _angular_patch(m, p["port"], side, lens, -.028)


def _cockpit_grid():
    bottom, top = WINDSCREEN_BOTTOM, WINDSCREEN_TOP
    start = [(z, pi/2) for z in _steps(COCKPIT_START, bottom[0][0], 7)]
    lower = [start]
    upper = []
    panels = []
    for b0, b1, t0, t1, n in zip(bottom, bottom[1:], top, top[1:], PANES):
        lower.append([_mix(b0, b1, u) for u in _steps(0, 1, n)])
        upper.append([_mix(t0, t1, u) for u in _steps(0, 1, n)])
        panels.append((lower[-1], upper[-1]))
    lower.append([_mix(bottom[-1], top[-1], v) for v in _steps(0, 1, FRAME_STEPS)])
    lower.append([_mix(top[-1], (COCKPIT_END, SIDE_HIGH), u) for u in _steps(0, 1, 9)])
    upper.append(lower[-1])
    return lower, upper, panels


def _flight_deck_shell(m, p, side, layout):
    lower, upper, panels = layout
    rows = _steps(0, 1, FRAME_STEPS)
    for path in lower:
        grid = [[(z, lerp(SIDE_LOW, t, v)) for v in rows] for z, t in path]
        _angular_patch(m, p["ivory"], side, grid)
        _angular_patch(m, p["interior"], side, grid, -.087, True)
    for path in upper:
        grid = [[(z, lerp(t, pi/2, v)) for v in rows] for z, t in path]
        _angular_patch(m, p["ivory"], side, grid)
        _angular_patch(m, p["interior"], side, grid, -.087, True)

    for index, (lower_edge, upper_edge) in enumerate(panels):
        def place(u, v):
            b0, b1 = lower_edge[0], lower_edge[-1]
            t0, t1 = upper_edge[0], upper_edge[-1]
            return _mix(_mix(b0, b1, u), _mix(t0, t1, u), v)

        mask = _param_ring(len(lower_edge)-1, FRAME_STEPS)
        outside = [place((u+1)*.5, (v+1)*.5) for u, v in mask]

        def contour(du, dv, shift=0):
            outline = []
            for u, v in mask:
                rounded = (abs(u)**13+abs(v)**13)**(-1/13)
                outline.append(place(.5+u*rounded*(.5-du)+shift, .5+v*rounded*(.5-dv)))
            return outline

        cut = contour(.035, .064, .010 if index==0 else 0)
        rim = contour(.052, .084, .010 if index==0 else 0)
        glass = contour(.074, .107, .010 if index==0 else 0)
        inside = contour(.058, .087, .010 if index==0 else 0)
        _frame_strip(m, p["joint"], side, outside, cut, 0, 0)
        _frame_strip(m, p["seam"], side, cut, rim, 0, -.009)
        _frame_strip(m, p["joint"], side, rim, glass, -.009, -.029, reveal=True)
        _frame_strip(m, p["interior"], side, glass, inside, -.029, -.087, reveal=True)
        _frame_strip(m, p["trim"], side, outside, inside, -.087, -.087, inside=True)
        center = place(.50, .50)
        patch = [[_mix(center, q, t) for q in glass+[glass[0]]] for t in (0., .18, .35, .56, .77, 1.)]
        _angular_patch(m, p["glass"], side, patch, -.029)

        if index == 0:
            arm = [place(u, v) for u, v in ((.67, .05), (.60, .27), (.46, .41))]
            blade = [place(u, v) for u, v in ((.40, .25), (.46, .41), (.54, .58))]
            tube(m, p["black"], [_body_point(side, *q, .020) for q in arm], .013, 8)
            tube(m, p["joint"], [_body_point(side, *q, .018) for q in blade], .017, 8)


def _fuselage(m, p):
    layout = _cockpit_grid()
    nose = divisions([COCKPIT_START, *(z for z in FUSELAGE.z if z<COCKPIT_START)], .083)
    cockpit = [z for path in layout[0] for z, _ in path[:-1]] + [COCKPIT_END]
    cargo = [CABIN_FRONT, CABIN_REAR, NOSE_BAY[1], *(z for pair in PORT_SPANS for z in pair)]
    cuts = sorted(set((COCKPIT_END, *cargo, *(z for z in FUSELAGE.z if z>COCKPIT_END))))
    tail = []
    for a, b in zip(cuts, cuts[1:]):
        if (a, b) in PORT_SPANS:
            tail.extend(_steps(a, b, 6)[:-1])
        else:
            tail.extend(samples(a, b, .270 if b<=8.35 else .164)[:-1])
    tail.append(cuts[-1])
    belly = nose[:-1]+cockpit[:-1]+tail
    shell_breaks = (BAY_ANGLE, _tide, _sea_glass, _pinstripe, _side_low)
    upper_belt = ("bay", "petrol", "yellow", "ivory")
    left = belly.index(NOSE_BAY[0])
    right = belly.index(NOSE_BAY[1])
    for side in (-1, 1):
        for zs in (belly[:left+1], belly[right:]):
            _shell_strip(m, p["bay"], side, zs, -pi/2, BAY_ANGLE, 7)
        for lo, hi, key, steps in zip(shell_breaks, shell_breaks[1:], upper_belt, (11, 3, 1, 8)):
            _shell_strip(m, p[key], side, belly, lo, hi, steps)
        _shell_strip(m, p["ivory"], side, nose, SIDE_LOW, pi/2, FRAME_STEPS)
        _flight_deck_shell(m, p, side, layout)
        _shell_strip(m, p["ivory"], side, tail, _side_high, pi/2, FRAME_STEPS)
        cabin = tail[tail.index(CABIN_FRONT):tail.index(CABIN_REAR)+1]
        _shell_strip(m, p["interior"], side, cabin, -.362, SIDE_LOW, 10, -.096, True)
        _shell_strip(m, p["interior"], side, cabin, SIDE_HIGH, pi/2, FRAME_STEPS, -.096, True)

        i = 0
        for a, b in PORT_SPANS:
            j, k = tail.index(a), tail.index(b)
            _shell_strip(m, p["ivory"], side, tail[i:j+1], _side_low, _side_high, FRAME_STEPS)
            _shell_strip(m, p["interior"], side, [z for z in tail[i:j+1] if CABIN_FRONT <= z <= CABIN_REAR],
                         SIDE_LOW, SIDE_HIGH, FRAME_STEPS, -.096, True)
            _port(m, p, side, tail[j:k+1])
            i = k
        _shell_strip(m, p["ivory"], side, tail[i:], _side_low, _side_high, FRAME_STEPS)
        _shell_strip(m, p["interior"], side, [z for z in tail[i:] if CABIN_FRONT <= z <= CABIN_REAR],
                     SIDE_LOW, SIDE_HIGH, FRAME_STEPS, -.096, True)
        _nose_well(m, p, side, belly[left:right+1])

    _lathe(m, (0, 4.462, 0), [
        (15.234, .1325, p["steel"]), (15.258, .123, p["hot"]),
        (15.272, .105, p["duct"]), (15.146, .092, p["black"]), (14.94, .069, p["black"]),
        (14.926, 0., p["black"])], segments=40)


def _rounded_outline(a, b, c, d, ru, rv):
    corners = ((c-ru, d-rv, 0), (a+ru, d-rv, pi/2), (a+ru, b+rv, pi), (c-ru, b+rv, 1.5*pi))
    return [(x+ru*cos(t), y+rv*sin(t)) for x, y, start in corners for t in _steps(start, start+pi/2, 4)]


def _body_stencils(m, p):
    for side in (-1, 1):
        skin = lambda z, t, depth=0: _body_point(side, z, t, depth)
        norm = lambda z, t: _body_normal(side, z, t)
        seam = lambda points, mat, width=.011, loop=False: _ribbon(m, p[mat], skin, norm, points, width, .006, loop, .055)
        legend = lambda text, color, at, w, h: _legend(m, text, color, skin, norm, at, w, h, reverse=side>0)
        legend("LUMA  PACIFIC", "#173e58", (-3.82, -.173), 7.46, .362)
        legend("ASTER SJ90", "#244653", (-11.40, -.125), 1.51, .116)
        legend("LP-090", "#edf1e8", (10.56, -.265), 1.39, .142)
        seam([(-13.98, t) for t in _steps(-1.36, 1.04, 25)], "seam", .009)
        seam([(-14.11, -.962), (-13.95, -.942), (-13.84, -.942)], "bay", .015)
        seam([(-14.20, -.878), (-13.96, -.878)], "bay", .016)

        doors = ((-9.78, -8.80, -.285, .658), (8.05, 8.94, -.325, .638),
                 (ROW_Z[10]-.341, ROW_Z[10]+.341, -.137, .586))
        for z0, z1, t0, t1 in doors:
            seam(_rounded_outline(z0, t0, z1, t1, .132, .064), "seam", .019, True)
            seam([(z0+.21, t0+.026), (z1-.18, t0+.026)], "white", .012)
            legend("EXIT", "#a94e37", ((z0+z1)*.5, t1+.058), .289, .051)
            handle = _rounded_outline(z1-.207, .063, z1-.068, .117, .026, .016)
            _decal(m, p["joint"], skin, norm, handle, .011, .045)
            seam([(z1-.178, .086), (z1-.102, .093)], "titanium", .014)
            for loc in (t0+.153, t1-.143):
                seam([(z0-.016, loc), (z0+.078, loc)], "titanium", .019)

        for z, t in ((-12.14, -.31), (-11.59, -.343)):
            socket = skin(z, t, .012)
            y = socket[1]
            tip_x = socket[0]+side*.12
            probe = [socket, (tip_x, y, z-.024), (tip_x, y+.005, z-.209)]
            tube(m, p["titanium"], probe, .017, 9)
            tube(m, p["black"], [(tip_x, y+.005, z-.207), (tip_x, y+.005, z-.234)], .012, 8)

        if side > 0:
            for z0, z1, t0, t1 in ((-7.57, -5.75, -.996, -.494), (5.66, 7.29, -1.019, -.477)):
                seam(_rounded_outline(z0, t0, z1, t1, .10, .055), "darkline", .019, True)
                for z in (z0+.24, z1-.26):
                    seam([(z-.058, t1-.090), (z+.064, t1-.09)], "titanium", .018)
                legend("CARGO", "#a0b7bc", ((z0+z1)*.5, t1-.103), .412, .082)

        seam([(12.44, -.44), (12.57, -.47), (12.74, -.47)], "darkline", .029)
        seam([(12.44, -.51), (12.57, -.54), (12.74, -.54)], "darkline", .023)

    for z, span, height in ((-7.08, .27, .165), (-3.84, .37, .255), (4.72, .29, .207)):
        crown = _body_point(1, z, pi/2)[1]
        _blade_aerial(m, p, 0, crown-.016, z, span, height)
    _blade_aerial(m, p, .26, 2.329, 5.34, .27, -.125)
    for t, z in ((pi/2, 1.66), (-pi/2, 3.91)):
        x, y, z = _body_point(1, z, t)
        up = 1 if t > 0 else -1
        ellipsoid(m, p["bay"], (x, y+.009*up, z), (.134, .048, .236), 16, 8)
        ellipsoid(m, p["nav_l"], (x, y+.047*up, z-.024), (.082, .041, .111), 16, 8)
    ellipsoid(m, p["lamp"], (0, 4.516, 15.232), (.052, .050, .088), 16, 8)


def _blade_aerial(m, p, x, y, z, chord, rise):
    base = [(x-.05, y, z-chord*.45), (x, y, z-chord*.57), (x+.05, y, z-chord*.45),
            (x+.03, y, z+chord*.50), (x-.03, y, z+chord*.50)]
    edge = [(x-.014, y+rise, z+chord*.02), (x, y+rise, z-chord*.025), (x+.014, y+rise, z+chord*.02),
            (x+.010, y+rise*.93, z+chord*.38), (x-.010, y+rise*.93, z+chord*.38)]
    for i, corner in enumerate(base):
        _face(m, p["ivory"], (base[i-1], corner, edge[i], edge[i-1]), sub(_mix(base[i-1], corner, .5), (x, y, z)))
    _face(m, p["ivory"], edge, (0, rise, 0))


# Stations give span, leading edge, chord, neutral height, thickness,
# camber and roll. The fin uses height as span and X as its neutral plane.
WING = Profile([
    (1.12, -3.36, 7.64, 2.908, .125, .010, .025),
    (1.68, -3.15, 7.21, 2.941, .124, .010, .032),
    (3.04, -2.68, 6.55, 3.079, .117, .011, .084),
    (4.18, -2.24, 6.01, 3.198, .115, .014, .105),
    (6.51, -1.334, 4.774, 3.358, .107, .013, .086),
    (9.40, -.098, 3.499, 3.594, .095, .011, .087),
    (11.57, .871, 2.446, 3.760, .091, .008, .119),
    (13.19, 1.614, 1.56, 3.925, .091, .006, .242),
    (13.71, 1.843, 1.27, 4.040, .102, .004, .651),
    (13.96, 2.102, 1.01, 4.322, .115, .002, 1.136),
    (14.098, 2.463, .763, 4.717, .124, 0., 1.339),
    (14.130, 2.723, .569, 4.971, .105, 0., 1.403),
    (14.132, 2.788, .465, 5.025, .098, 0., 1.427),
])
STABILIZER = Profile([
    (.53, 10.37, 4.016, 4.594, .125, 0., .045),
    (1.44, 10.69, 3.60, 4.638, .111, .003, .064),
    (3.18, 11.77, 2.52, 4.76, .101, .006, .066),
    (4.93, 12.925, 1.448, 4.894, .091, .006, .078),
    (5.30, 13.193, 1.16, 4.930, .087, .004, .104),
    (5.38, 13.279, .98, 4.942, .082, .004, .104),
])
FIN = Profile([
    (4.92, 8.19, 6.03, 0., .123, 0., 0.),
    (5.44, 8.67, 5.54, 0., .114, 0., 0.),
    (6.055, 9.40, 4.74, 0., .106, 0., 0.),
    (6.65, 9.76, 4.236, 0., .101, 0., 0.),
    (7.52, 10.34, 3.50, 0., .096, 0., 0.),
    (8.45, 11.005, 2.612, 0., .088, 0., 0.),
    (8.86, 11.33, 2.085, 0., .084, 0., 0.),
    (9.016, 11.515, 1.865, 0., .078, 0., 0.),
    (9.066, 11.688, 1.569, 0., .071, 0., 0.),
])
PYLON = Profile([
    (2.51, -2.92, 3.07, 0., .144, 0., 0.),
    (2.719, -2.88, 3.15, 0., .159, .001, 0.),
    (2.890, -2.61, 3.195, 0., .171, .001, 0.),
    (3.02, -2.31, 3.105, 0., .199, .001, 0.),
    (3.195, -1.867, 2.73, 0., .224, 0., 0.),
    (3.26, -1.81, 2.58, 0., .242, 0., 0.),
])
FOIL_HINGE = .758
CONTROL_START = .770
CHORD = (0, .007, .019, .038, .064, .092, .127, .165, .21, .261, .316, .375, .433, .49,
         .557, .623, .695, .732, FOIL_HINGE, CONTROL_START, .803, .845, .886, .922, .951, .973, .988, 1.)
MAIN_BAY_X = (1.77, 2.996)
MAIN_BAY_F = (.49, .695)
CONTROLS = (('InnerFlap', 2.824, 5.482), ('OuterFlap', 5.515, 9.347), ('Aileron', 9.378, 13.23))


def _foil_point(profile, sign, s, f, face, vertical=False, shift=0):
    leading, chord, base, thickness, camber, roll = profile(s)
    f = clamp(f)
    shape = .2969*sqrt(f)-f*(.126+f*(.3516-f*(.2843-.1036*f)))
    lift = chord*(camber*sin(pi*f)+5*face*thickness*shape)
    z = leading+chord*f
    if vertical:
        return (shift+base+lift, s, z)
    return sign*(s-lift*sin(roll)), base+lift*cos(roll), z


def _foil_normal(profile, sign, s, f, face, vertical=False):
    ds = sub(_foil_point(profile, sign, min(profile.z[-1], s+.003), f, face, vertical),
             _foil_point(profile, sign, max(profile.z[0], s-.003), f, face, vertical))
    df = sub(_foil_point(profile, sign, s, f+.0005, face, vertical),
             _foil_point(profile, sign, s, f-.0005, face, vertical))
    return mul(unit(cross(df, ds)), -face if vertical else sign*face)


def _foil_surfaces(m, points, profile, side, span, chord, get_material, vertical=False):
    for face in (-1, 1):
        rows = [[points(s, f, face) for f in chord] for s in span]
        ns = [[_foil_normal(profile, side, s, f, face, vertical) for f in chord] for s in span]
        for i, (a, b) in enumerate(zip(span, span[1:])):
            for j, (lo, hi) in enumerate(zip(chord, chord[1:])):
                mat = get_material((a+b)*.5, (lo+hi)*.5, face)
                if mat:
                    ix = ((i, j), (i+1, j), (i+1, j+1), (i, j+1))
                    normals = [ns[r][k] for r, k in ix]
                    _face(m, mat, [rows[r][k] for r, k in ix], normals[0], normals)


def _foil_caps(m, mat, points, span, chord, outward):
    for s, sign in ((span[0], -1), (span[-1], 1)):
        rim = [[points(s, f, face) for face in (-1, 1)] for f in chord]
        _sheet(m, mat, rim, mul(outward, sign))


def _foil_cut(m, mat, points, span, chord, forward):
    _sheet(m, mat, [[points(s, chord, face) for face in (-1, 1)] for s in span], (0, 0, forward))


def _foil_patch(m, p, points, profile, side, span, chord, mat, vertical=False):
    _foil_surfaces(m, points, profile, side, span, chord, lambda *_: p[mat], vertical)
    _foil_caps(m, p[mat], points, span, chord, (0, 1, 0) if vertical else (side, 0, 0))


def _wing(m, p, side):
    name = 'L' if side < 0 else 'R'
    cuts = CONTROLS[0][1]-.016, CONTROLS[-1][2]+.016
    span = divisions([*WING.z, *MAIN_BAY_X, *cuts, 13.76, 14.066, 14.123,
                      *(value for control in CONTROLS for value in control[1:])], .278)
    point = lambda s, f, face: _foil_point(WING, side, s, f, face)

    def skin(s, f, face):
        if MAIN_BAY_X[0] < s < MAIN_BAY_X[1] and MAIN_BAY_F[0] < f < MAIN_BAY_F[1] and face < 0:
            return None
        if cuts[0] < s < cuts[1] and f > FOIL_HINGE:
            return None
        if s > 14.123:
            return p["ivory"]
        if s > 14.066:
            return p["aqua"]
        if s > 13.76:
            return p["bay"]
        if f < .064:
            return p["brightmetal"]
        return p["panel"] if .165 < f < .695 else p["ivory"]

    _foil_surfaces(m, point, WING, side, span, CHORD, skin)
    _foil_caps(m, p["ivory"], point, span, CHORD, (side, 0, 0))
    _foil_caps(m, p["seam"], point, list(cuts), [f for f in CHORD if f >= FOIL_HINGE], (-side, 0, 0))
    _foil_cut(m, p["seam"], point, [s for s in span if cuts[0] <= s <= cuts[1]], FOIL_HINGE, 1)

    trailing = [f for f in CHORD if f >= CONTROL_START]
    for part, lo, hi in CONTROLS:
        moving_span = [s for s in span if lo <= s <= hi]
        pivot = _mix(point(lo+.018, FOIL_HINGE, 1), point(lo+.018, FOIL_HINGE, -1), .5)
        wing_part = m.part(part+name, pivot)
        _foil_patch(wing_part, p, point, WING, side, moving_span, trailing, 'flap')
        _foil_cut(wing_part, p["darkline"], point, moving_span, CONTROL_START, -1)
        for s in (lo+.076, hi-.076):
            a, b = [(_mix(point(s, f, 1), point(s, f, -1), .46)) for f in (.744, .797)]
            tube(m, p["steel"], [a, b], .019, 8)

    mount = lambda s, f, gap=0: add(point(s, f, 1), mul(norm(s, f), gap))
    norm = lambda s, f: _foil_normal(WING, side, s, f, 1)
    for a, b in ((3.09, 4.97), (5.04, 6.78), (6.85, 8.60), (8.67, 9.28)):
        outline = [(a, .55), (b, .574), (b-.028, .729), (a+.030, .729)]
        _ribbon(m, p["seam"], mount, norm, outline, .0055, .0065, True, .07)
        _ribbon(m, p["white"], mount, norm, [(a+.24, .701), (a+.57, .704)], .012, .008, step=.08)
    for s in (3.43, 5.94, 8.22):
        q = point(s, .813, -1)
        ellipsoid(m, p["flap"], (q[0], q[1]-.047, q[2]-.044), (.155, .174, .629), 24, 12)
        ellipsoid(m, p["seam"], (q[0], q[1]-.088, q[2]+.482), (.083, .097, .31), 20, 10)

    # Lenses are mounted in the outboard leading edge and alongside the roots.
    x, y, z = point(13.875, .013, 1)
    ellipsoid(m, p["darkline"], (x, y+.005, z-.009), (.114, .089, .193), 18, 10)
    ellipsoid(m, p["nav_l" if side < 0 else "nav_r"], (x+side*.061, y+.006, z-.077), (.080, .059, .120), 20, 10)
    ellipsoid(m, p["lamp"], (x+side*.046, y+.017, z+.114), (.055, .052, .078), 16, 8)
    x, y, z = point(2.26, .013, -1)
    ellipsoid(m, p["joint"], (x, y-.020, z-.045), (.229, .086, .122), 20, 10)
    for delta in (-.086, .086):
        ellipsoid(m, p["brightmetal"], (x+delta, y-.021, z-.095), (.081, .058, .047), 18, 10)
        ellipsoid(m, p["lamp"], (x+delta, y-.024, z-.123), (.059, .044, .035), 16, 8)
    _main_well(m, p, side, point, span)


def _tail(m, p):
    for side in (-1, 1):
        name = 'L' if side < 0 else 'R'
        span = divisions([*STABILIZER.z, 1.10, 1.125, 5.251, 5.278, 5.318], .199)
        at = lambda s, f, face: _foil_point(STABILIZER, side, s, f, face)
        keep = lambda s, f, _: (None if 1.10 < s < 5.278 and f > FOIL_HINGE else
                               p['bay' if s > 5.318 else 'aqua' if s > 5.251 else 'brightmetal' if f < .064 else 'ivory'])
        _foil_surfaces(m, at, STABILIZER, side, span, CHORD, keep)
        _foil_caps(m, p["flap"], at, span, CHORD, (side, 0, 0))
        hinge = [s for s in span if 1.10 <= s <= 5.278]
        flap = [s for s in span if 1.125 <= s <= 5.251]
        tail_end = [c for c in CHORD if c >= CONTROL_START]
        _foil_cut(m, p["joint"], at, hinge, FOIL_HINGE, 1)
        elevator = m.part('Elevator'+name, _mix(at(2.9, FOIL_HINGE, 1), at(2.9, FOIL_HINGE, -1), .5))
        _foil_patch(elevator, p, at, STABILIZER, side, flap, tail_end, 'flap')
        _foil_cut(elevator, p["darkline"], at, flap, CONTROL_START, -1)
        _foil_caps(m, p["seam"], at, hinge, [f for f in CHORD if f >= FOIL_HINGE], (-side, 0, 0))

    span = divisions([*FIN.z, 5.776, 5.812, 8.815, 8.85], .126)
    fin_point = lambda y, f, face: _foil_point(FIN, 1, y, f, face, True)
    _foil_surfaces(m, fin_point, FIN, 1, span, CHORD, lambda y, f, _: (
        None if 5.776 < y < 8.85 and f > FOIL_HINGE else p['ivory' if y > 9.016 else 'bay']), True)
    _foil_caps(m, p["bay"], fin_point, span, CHORD, (0, 1, 0))
    tail_hinge = [y for y in span if 5.776 <= y <= 8.85]
    _foil_cut(m, p["darkline"], fin_point, tail_hinge, FOIL_HINGE, 1)
    _foil_caps(m, p["darkline"], fin_point, tail_hinge,
               [f for f in CHORD if f >= FOIL_HINGE], (0, -1, 0))
    rudder = m.part('Rudder', (0., 7.19, fin_point(7.19, FOIL_HINGE, 1)[2]))
    move = [y for y in span if 5.812 <= y <= 8.815]
    finish = [f for f in CHORD if f >= CONTROL_START]
    _foil_patch(rudder, p, fin_point, FIN, 1, move, finish, 'bay', True)
    _foil_cut(rudder, p["seam"], fin_point, move, CONTROL_START, -1)

    def seal(y, f, face):
        x, y, z = fin_point(y, f, face)
        return x*.40, y, z

    for ys, fs in ((tail_hinge, (.748, .758, .770, .788)),
                   (span[span.index(5.776)-1:span.index(5.812)+1], (.774, .803, .845, .921, .97, .996)),
                   (span[span.index(8.815):span.index(8.85)+2], (.774, .803, .845, .921, .97, .996))):
        _foil_patch(m, p, seal, FIN, 1, ys, fs, 'darkline', True)

    for side in (-1, 1):
        def surface(z, y, depth=0):
            lead, length, *_ = FIN(y)
            x, _, _ = fin_point(y, (z-lead)/length, side)
            return x+side*depth, y, z

        def normal(z, y):
            lead, length, *_ = FIN(y)
            return _foil_normal(FIN, 1, y, (z-lead)/length, side, True)

        wave_join = [(9.889, 6.652), (10.283, 6.689), (11.639, 6.346), (12.661, 6.455)]
        _decal(m, p["petrol"], surface, normal,
               [(9.606, 6.264), (10.03, 6.012), (12.708, 5.895), *reversed(wave_join)], .014, .184)
        _decal(m, p["aqua"], surface, normal, [*wave_join, (12.791, 6.765), (12.686, 6.758),
               (12.555, 6.541), (11.648, 6.430), (10.302, 6.801), (9.943, 6.749)], .014, .184)
        _decal(m, p["white"], surface, normal,
               [(11.735, 8.359), (11.868, 7.750), (12.544, 7.586), (11.868, 7.486),
                (11.687, 6.990), (11.614, 7.484), (10.936, 7.501), (11.620, 7.748)], .010, .151)
        _decal(m, p["yellow"], surface, normal,
               [(12.210, 8.170), (12.265, 8.038), (12.395, 7.977), (12.263, 7.941),
                (12.205, 7.825), (12.158, 7.943), (12.043, 7.98), (12.156, 8.029)], .011, .06)

    # The dorsal fillet fairs the front of the fin into the fuselage crown.
    dorsal = [(.0, 7.018, 5.729), (.095, 7.38, 5.780), (.136, 8.04, 5.883),
              (.160, 8.58, 6.040), (.149, 9.22, 6.175), (.112, 9.58, 6.136)]
    for side in (-1, 1):
        rows = [[(side*w*f, y-(.26*abs(f)**.8), z) for f in _steps(0, 1, 8)] for w, z, y in dorsal]
        _sheet(m, p["ivory"], rows, (side, 1, -.21))


def _lathe(m, center, profile, segments=48, axis='z', closed=False):
    """Sweep axial position, radius and the material for the next band."""
    if axis == 'z':
        orient = lambda a, r, t: (r*cos(t), r*sin(t), a)
    else:
        orient = lambda a, r, t: (a, r*cos(t), r*sin(t))
    angles = tuple(tau*i/segments for i in range(segments))
    n = len(profile)
    rows = [[add(center, orient(a, r, t)) for t in angles] for a, r, _ in profile]
    normals = []
    for i, (a, r, _) in enumerate(profile):
        before = profile[(i-1)%n] if closed or i else profile[i]
        after = profile[(i+1)%n] if closed or i+1<n else profile[i]
        d0 = unit((a-before[0], r-before[1], 0)) if before is not profile[i] else (0, 0, 0)
        d1 = unit((after[0]-a, after[1]-r, 0)) if after is not profile[i] else (0, 0, 0)
        da, dr, _ = unit(add(d0, d1))
        normals.append([unit(orient(-dr, da if r else 0., t)) for t in angles])
    for i in range(n if closed else n-1):
        j = (i+1)%n
        for a in range(segments):
            b = (a+1)%segments
            coords = ((i, a), (i, b), (j, b), (j, a))
            ns = [normals[h][k] for h, k in coords]
            _face(m, profile[i][2], [rows[h][k] for h, k in coords], ns[0], ns)


def _panel_plate(m, p, rim, facing, thick, skin, liner):
    inner = [sub(q, mul(facing, thick)) for q in rim]
    _face(m, p[skin], rim, facing)
    _face(m, p[liner], inner, mul(facing, -1))
    for i, a in enumerate(rim):
        outward = cross(sub(a, rim[i-1]), facing)
        _face(m, p['steel'], (rim[i-1], a, inner[i], inner[i-1]), outward)


def _nose_well(m, p, side, zs):
    point = lambda z, t: _body_point(side, z, t)
    floor = [[point(z, t) for t in _steps(-pi/2, BAY_ANGLE, 7)] for z in zs]
    head = [[add(q, (0, .318, 0)) for q in row] for row in floor]
    _sheet(m, p['black'], head, (0, -1, 0))
    _sheet(m, p['duct'], [[r[-1], h[-1]] for r, h in zip(floor, head)], (-side, 0, 0))
    for i, sign in ((0, 1), (-1, -1)):
        _sheet(m, p['steel'], [[q, h] for q, h in zip(floor[i], head[i])], (0, 0, sign))

    a, b = [point(z, BAY_ANGLE) for z in (zs[0]+.069, zs[-1]-.069)]
    pivot = _mix(a, b, .5)
    door = m.part('NoseBayDoor'+('L' if side<0 else 'R'), pivot)
    rim = [a, b, add(b, (side*.108, -.431, -.086)), add(b, (side*.109, -.601, -.282)),
           add(a, (side*.146, -.584, .206)), add(a, (side*.105, -.342, .080))]
    _panel_plate(door, p, rim, (side, 0, 0), .044, 'bay', 'panel')
    for q in (.18, .79):
        joint = add(_mix(a, b, q), (-side*.023, .017, 0))
        tube(m, p['steel'], [add(joint, (0, 0, -.069)), add(joint, (0, 0, .069))], .051, 11)
    lower = add(pivot, (side*.054, -.331, -.057))
    tube(m, p['titanium'], [add(pivot, (-side*.201, .102, .193)), lower], .028, 10)


def _main_well(m, p, side, point, span):
    positions = [s for s in span if MAIN_BAY_X[0] <= s <= MAIN_BAY_X[1]]
    chord = [f for f in CHORD if MAIN_BAY_F[0] <= f <= MAIN_BAY_F[1]]
    floor = [[point(s, f, -1) for f in chord] for s in positions]
    lid = [[add(v, (0, .226, 0)) for v in r] for r in floor]
    _sheet(m, p['black'], lid, (0, -1, 0))
    for i, sign in ((0, 1), (-1, -1)):
        _sheet(m, p['duct'], [[a, b] for a, b in zip(floor[i], lid[i])], (side*sign, 0, 0))
        _sheet(m, p['duct'], [[a[i], b[i]] for a, b in zip(floor, lid)], (0, 0, sign))
    a, b = [point(2.965, f, -1) for f in (.496, .692)]
    c, d = add(b, (side*.235, -.753, -.103)), add(a, (side*.242, -.777, .298))
    rim = [a, b, add(b, (side*.137, -.491, -.036)), c, d, add(a, (side*.13, -.461, .111))]
    pivot = _mix(a, b, .5)
    name = 'L' if side < 0 else 'R'
    door = m.part('MainBayDoor'+name, pivot)
    _panel_plate(door, p, rim, (side, 0, 0), .049, 'panel', 'ivory')
    for t in (.18, .84):
        v = add(_mix(a, b, t), (-side*.033, .015, 0))
        tube(m, p['steel'], [add(v, (0, 0, -.071)), add(v, (0, 0, .071))], .048, 12)
    tube(m, p['steel'], [add(pivot, (-side*.352, .134, .224)), add(pivot, (side*.087, -.494, .06))], .036, 10)


def _wheel(m, p, center, radius, width):
    half = width*.5
    case = [(-.984, .536, 'sidewall'), (-1.043, .606, 'sidewall'), (-1.074, .716, 'sidewall'),
            (-1.047, .815, 'sidewall'), (-.970, .891, 'sidewall'), (-.855, .956, 'rubber'),
            (-.652, .997, 'rubber'), (-.569, 1., 'rubber'), (-.468, 1., 'rubber'),
            (-.444, .981, 'sidewall'), (-.364, .981, 'rubber'), (-.334, 1., 'rubber'),
            (-.148, 1., 'rubber'), (-.120, .985, 'sidewall'), (-.053, .985, 'rubber'), (-.024, 1., 'rubber')]
    case = case+[(0., 1., 'rubber')]+[(-a, r, key) for a, r, key in reversed(case)]
    _lathe(m, center, [(a*half, r*radius, p[key]) for a, r, key in case], 48, 'x', closed=True)
    ends = [(-1.08, 0., 'steel'), (-1.08, .209, 'titanium'), (-1.093, .274, 'steel'),
            (-1.019, .373, 'duct'), (-.875, .396, 'black'), (-.866, .448, 'steel'),
            (-1.042, .48, 'steel'), (-1.047, .532, 'titanium'), (-1.015, .561, 'steel'),
            (-.917, .586, 'hot'), (.917, .586, 'steel'), (.995, .548, 'titanium'),
            (1.047, .527, 'steel'), (1.042, .478, 'steel'), (.866, .448, 'black'),
            (.875, .396, 'duct'), (1.019, .373, 'steel'), (1.093, .274, 'titanium'),
            (1.08, .209, 'steel'), (1.08, 0., 'black')]
    _lathe(m, center, [(a*half, r*radius, p[key]) for a, r, key in ends], 40, 'x')
    x, y, z = center
    for side in (-1, 1):
        for i in range(9):
            t = tau*i/9
            yy, zz = y+radius*.321*cos(t), z+radius*.321*sin(t)
            tube(m, p['brightmetal'], [(x+side*half*.995, yy, zz), (x+side*half*1.135, yy, zz)], radius*.039, 6)
        t = 1.18
        yy, zz = y+radius*.441*cos(t), z+radius*.441*sin(t)
        tube(m, p['titanium'], [(x+side*half*.92, yy, zz), (x+side*half*1.12, yy, zz)], .012, 8)


def _gear(m, p):
    def strut(key, radius, *points, sides=14):
        tube(m, p[key], points, radius, sides)

    z = NOSE_Z
    first = (-.159, NOSE_RADIUS, z)
    _wheel(m.part('WheelNoseL', first), p, first, NOSE_RADIUS, .194)
    m.instance('WheelNoseR', 'WheelNoseL', (.159, NOSE_RADIUS, z))
    upper, neck, fork = (0, 2.678, z+.112), (0, 1.468, z+.088), (0, .712, z+.055)
    strut('steel', .152, upper, (0, 2.45, z+.105), neck)
    strut('titanium', .101, neck, fork)
    strut('ivory', .127, (0, 2.468, z+.123), (0, 1.493, z+.095))
    strut('steel', .145, (0, 1.398, z+.084), (0, 1.536, z+.089))
    strut('steel', .067, (-.245, NOSE_RADIUS, z), (.245, NOSE_RADIUS, z))
    for side in (-1, 1):
        strut('titanium', .075, fork, (side*.077, .594, z+.036), (side*.077, NOSE_RADIUS, z))
        strut('steel', .058, (side*.09, 2.607, z-.63), (side*.123, 1.865, z-.239),
              (side*.098, 1.731, z+.082))
        strut('rubber', .022, (side*.124, 2.671, z+.147), (side*.232, 2.294, z+.219),
              (side*.208, 1.337, z+.185), (side*.123, .823, z+.126), (side*.113, .733, z+.038), sides=9)
    # Nose gear torque links and a forward-facing taxi lamp.
    for y, dz in ((1.281, .106), (1.088, .345), (.783, .061)):
        strut('steel', .062, (-.148, y, z+dz), (.148, y, z+dz))
    for sx in (-.109, .109):
        strut('titanium', .042, (sx, 1.28, z+.105), (sx, 1.091, z+.346), (sx, .78, z+.059))
    ellipsoid(m, p['steel'], (0, 1.113, z-.174), (.147, .129, .097), 20, 10)
    ellipsoid(m, p['lamp'], (0, 1.119, z-.241), (.112, .090, .059), 18, 10)

    z = MAIN_Z
    center = (-MAIN_TRACK-.208, MAIN_RADIUS, z)
    _wheel(m.part('WheelMainLOuter', center), p, center, MAIN_RADIUS, .294)
    m.instance('WheelMainLInner', 'WheelMainLOuter', (-MAIN_TRACK+.208, MAIN_RADIUS, z))
    m.instance('WheelMainROuter', 'WheelMainLOuter', (MAIN_TRACK+.208, MAIN_RADIUS, z))
    m.instance('WheelMainRInner', 'WheelMainLOuter', (MAIN_TRACK-.208, MAIN_RADIUS, z))
    for side in (-1, 1):
        x = side*MAIN_TRACK
        anchor, collar, lower = (x-side*.099, 3.023, z+.165), (x, 1.831, z+.134), (x, .954, z+.053)
        strut('ivory', .174, anchor, (x, 2.697, z+.155), collar)
        strut('titanium', .122, collar, lower)
        strut('steel', .191, (x, 1.80, z+.136), (x, 1.907, z+.138))
        strut('steel', .139, (x, 1.06, z+.071), (x, .871, z+.015), (x, MAIN_RADIUS, z))
        strut('steel', .095, (x-.399, MAIN_RADIUS, z), (x+.399, MAIN_RADIUS, z))
        strut('titanium', .078, (x-side*.517, 2.938, z-.743), (x-side*.186, 2.32, z-.332),
              (x, 1.897, z+.118))
        strut('ivory', .104, (x-side*.527, 2.940, z-.744), (x-side*.236, 2.421, z-.421))
        strut('steel', .075, (x+side*.473, 2.935, z+.459), (x+side*.139, 2.382, z+.317),
              (x, 2.229, z+.164))
        for off in (-.133, .133):
            strut('steel', .038, (x+off, 1.658, z+.155), (x+off, 1.296, z+.455), (x+off, .918, z+.074))
        for y, dz in ((1.654, .154), (1.294, .456), (.917, .074)):
            strut('titanium', .061, (x-.174, y, z+dz), (x+.174, y, z+dz))
        for off in (-.023, .034):
            strut('rubber', .025, (x+side*.205, 2.87, z-.07+off), (x+side*.257, 2.43, z+.204+off),
                  (x+side*.213, 1.903, z+.235+off), (x+side*.147, 1.057, z+.172+off),
                  (x+side*.064, .732, z+.033+off), sides=9)
        rounded_box(m, p['orange'], (x+side*.171, 2.524, z+.136), (.067, .163, .135), .019)


NACELLE = [
    (-4.210, .885, 'brightmetal'), (-4.185, .953, 'brightmetal'), (-4.126, 1.017, 'brightmetal'),
    (-4.025, 1.063, 'brightmetal'), (-3.895, 1.093, 'brightmetal'), (-3.802, 1.108, 'bay'),
    (-3.734, 1.114, 'petrol'), (-3.510, 1.127, 'petrol'), (-3.24, 1.131, 'petrol'),
    (-2.742, 1.117, 'petrol'), (-1.88, 1.053, 'petrol'), (-1.187, .978, 'aqua'),
    (-1.130, .97, 'petrol'), (-.629, .895, 'petrol'), (-.510, .873, 'bay'),
    (-.201, .812, 'bay'), (.121, .739, 'steel'), (.308, .696, 'hot'), (.429, .671, 'hot'),
    (.482, .641, 'hot'),
]
ENGINE_PROFILE = Profile([(z, r) for z, r, _ in NACELLE])


def _engine(m, p, side):
    x, y = ENGINE_X*side, ENGINE_Y
    name = 'L' if side < 0 else 'R'
    rings = []
    for i, (a, _, key) in enumerate(NACELLE[:-1]):
        rings.extend((z, ENGINE_PROFILE(z)[0], p[key]) for z in samples(a, NACELLE[i+1][0], .124)[:-1])
    inside = [(.482, .641, 'hot'), (.476, .613, 'hot'), (.355, .599, 'duct'), (.129, .585, 'duct'),
              (-.306, .582, 'duct'), (-.832, .624, 'duct'), (-1.55, .696, 'duct'), (-2.40, .798, 'duct'),
              (-3.06, .842, 'duct'), (-3.53, .856, 'duct'), (-3.831, .850, 'duct'),
              (-4.018, .852, 'brightmetal'), (-4.157, .859, 'brightmetal'), (-4.194, .867, 'brightmetal')]
    rings.extend((z, r, p[key]) for z, r, key in inside)
    _lathe(m, (x, y, 0), rings, 64, closed=True)

    # A recessed dark stator closes the forward duct. The tail has its own annulus.
    stator = [(-3.412, 0., 'black'), (-3.403, .303, 'black'), (-3.361, .699, 'duct'), (-3.338, .854, 'duct')]
    _lathe(m, (x, y, 0), [(z, r, p[key]) for z, r, key in stator], 48)
    diffuser = [(-.946, .052, 'duct'), (-.895, .364, 'duct'), (-.53, .431, 'black'),
                (-.45, .597, 'duct'), (-.338, .585, 'hot'), (-.349, .349, 'hot'),
                (-.110, .329, 'hot'), (.333, .298, 'hot'), (.656, .238, 'hot'),
                (.816, .169, 'steel'), (.856, .095, 'steel'), (.864, 0., 'steel')]
    _lathe(m, (x, y, 0), [(z, r, p[key]) for z, r, key in diffuser], 52)
    for i in range(13):
        a = tau*i/13
        def q(r, t, z):
            return x+r*cos(a+t), y+r*sin(a+t), z
        vane = [q(.332, 0, -.203), q(.603, .062, -.296), q(.602, .098, .069), q(.307, .042, .206)]
        _panel_plate(m, p, vane, unit((sin(a), -cos(a), .11)), .014, 'hot', 'duct')

    _fan(m.part('EngineFan'+name, (x, y, FAN_Z)), p, x, y)

    def cowl(z, t, gap=0):
        radius = ENGINE_PROFILE(z)[0]+gap
        return x+side*radius*cos(t), y+radius*sin(t), z

    def normal(z, t):
        slope = (ENGINE_PROFILE(z+.001)[0]-ENGINE_PROFILE(z-.001)[0])/.002
        return unit((side*cos(t), sin(t), -slope))

    _legend(m, 'LUMA', '#edf2e8', cowl, normal, (-2.68, -.045), 1.625, .390, reverse=side>0,
            step=.064, offset=.009)
    access = _rounded_outline(-3.6, -.70, -.772, .58, .160, .119)
    _ribbon(m, p['darkline'], cowl, normal, access, .014, .009, True, .07)
    for a in (-3.155, -2.569, -1.93, -1.377):
        _ribbon(m, p['brightmetal'], cowl, normal, [(a-.075, -.681), (a+.067, -.681)], .047, .011)
    for t in (.79, .859, .928, .998):
        _ribbon(m, p['bay'], cowl, normal, [(-1.87, t), (-1.57, t+.032)], .021, .010)
    span = divisions(PYLON.z, .097)
    point = lambda s, f, face: _foil_point(PYLON, 1, s, f, face, True, x)
    _foil_patch(m, p, point, PYLON, 1, span, CHORD, 'panel', True)


def _fan(m, p, x, y):
    spinner = [(-3.996, 0., 'joint'), (-3.985, .054, 'joint'), (-3.947, .106, 'joint'),
               (-3.876, .153, 'joint'), (-3.767, .187, 'joint'), (-3.639, .211, 'alloy'),
               (-3.523, .216, 'alloy'), (-3.512, 0., 'alloy')]
    _lathe(m, (x, y, 0), [(z, r, p[key]) for z, r, key in spinner], 56)
    taper = Profile([(z, r) for z, r, _ in spinner[:-1]])
    spiral = []
    for t in _steps(0, 1, 28):
        z = lerp(-3.991, -3.724, t**1.18)
        a = .63+5.25*t
        r = taper(z)[0]+.004
        spiral.append((x+r*cos(a), y+r*sin(a), z-.008))
    tube(m, p['white'], spiral, .012, 8)

    foil = ((.178, .052, -3.620, .278, .129), (.253, .009, -3.635, .277, .155),
            (.356, -.058, -3.643, .254, .167), (.490, -.144, -3.626, .241, .153),
            (.641, -.244, -3.586, .213, .128), (.763, -.326, -3.555, .189, .103),
            (.829, -.371, -3.545, .161, .081))
    chord = (0, .073, .16, .29, .46, .64, .81, .94, 1)
    for i in range(18):
        base = tau*i/18
        rows = []
        for sign in (-1, 1):
            grid = []
            for r, sweep, z, width, pitch in foil:
                grid.append([(x+r*cos(base+sweep+width*(f-.5)), y+r*sin(base+sweep+width*(f-.5)),
                              z+pitch*(f-.44)-.027*sin(pi*f)+sign*.013*sin(pi*f)) for f in chord])
            rows.append(grid)
            for j in range(len(chord)-1):
                _sheet(m, p['titanium' if j<2 and sign<0 else 'alloy'], [r[j:j+2] for r in grid], (0, 0, sign))
        for j in (0, -1):
            radial = sub(rows[0][j][4], (x, y, 0))
            _sheet(m, p['alloy'], [[a, b] for a, b in zip(rows[0][j], rows[1][j])],
                   (radial[0]*(1 if j else -1), radial[1]*(1 if j else -1), 0))


def _interior_width(z, y, space=.101):
    w, center, h = FUSELAGE(z)
    return (w-space)*sqrt(max(0., 1-((y-center)/(h-space))**2))


def _floor(m, p, start, end):
    spans = samples(start, end, .176)
    rows = [[(-_interior_width(z, FLOOR, .104), FLOOR, z), (-.589, FLOOR, z),
             (.033, FLOOR, z), (_interior_width(z, FLOOR, .104), FLOOR, z)] for z in spans]
    for i, mat in enumerate(('carpet', 'runner', 'carpet')):
        _sheet(m, p[mat], [r[i:i+2] for r in rows], (0, 1, 0))
    for x in (-.589, .033):
        tube(m, p['trim'], [(x, FLOOR+.002, start), (x, FLOOR+.002, end)], .014, 8)


def _bulkhead(m, p, z, thickness, color):
    w, center, h = FUSELAGE(z)
    t0 = -.35
    rim = [((w-.074)*cos(t), max(FLOOR, center+(h-.075)*sin(t))) for t in _steps(t0, pi-t0, 32)]
    m.profile(p[color], rim, z-thickness*.5, z+thickness*.5)


def _seat_pad(m, mat, x, z):
    angles = tuple(tau*i/20 for i in range(20))
    spec = ((.353, .177, .208), (.388, .213, .237), (.434, .218, .244), (.467, .207, .227), (.478, .182, .201))
    rings, normals = [], []
    for i, (y, w, depth) in enumerate(spec):
        row, ns = [], []
        for a in angles:
            u, v = cos(a), sin(a)
            px, pz = abs(u)**.48, abs(v)**.49
            row.append((x+w*(px if u>0 else -px), FLOOR+y, z+depth*(pz if v>0 else -pz)))
            ns.append(unit((u, (i-1.6)*.51, v)))
        rings.append(row)
        normals.append(ns)
    for i, t in enumerate(angles):
        j = (i+1)%len(angles)
        _sheet(m, mat, [[r[i], r[j]] for r in rings], (cos(t), 0, sin(t)), [[r[i], r[j]] for r in normals])
    _face(m, mat, rings[0], (0, -1, 0))
    _face(m, mat, rings[-1], (0, 1, 0))


def _seat(m, p, x, z, pilot=False):
    cloth = p['leather' if pilot else 'seat']
    edge = p['trim' if pilot else 'seat_shell']
    size = 1.045 if pilot else 1.
    n = 16
    # Tapered slimline shell. The rolled edge and the upholstery follow it.
    stations = ((.397, .126, .177, .072), (.458, .145, .198, .076), (.614, .186, .211, .058),
                (.834, .217, .215, .048), (1.004, .249, .186, .054),
                (1.109, .276, .158, .058), (1.153, .280, .126, .044), (1.17, .280, .089, .030))
    rings, normals = [], []
    for y, dz, w, h in stations:
        ring, ns = [], []
        for i in range(n):
            a = tau*i/n
            sx, sz = cos(a), sin(a)
            px, pz = abs(sx)**.50, abs(sz)**.57
            ring.append((x+w*(px if sx>0 else -px), FLOOR+y*size, z+dz+h*(pz if sz>0 else -pz)))
            ns.append(unit((sx*.71, .10, sz)))
        rings.append(ring)
        normals.append(ns)
    for i in range(n):
        j = (i+1)%n
        front = sin(tau*(i+.5)/n)<-.306
        for k in range(len(rings)-1):
            fabric = p['fabric'] if k>=4 and not pilot else cloth if front else edge
            _sheet(m, fabric, [[r[i], r[j]] for r in rings[k:k+2]], (0, 0, 0),
                   [[r[i], r[j]] for r in normals[k:k+2]])
    _face(m, edge, rings[0], (0, -1, 0))
    _face(m, edge if pilot else p['fabric'], rings[-1], (0, 1, 0))
    rounded_box(m, edge, (x, FLOOR+.335, z-.036), (.444, .115, .439), .021)
    _seat_pad(m, cloth, x, z-.055)
    for d, angle in ((-.139, 14), (.139, -14)):
        m.box(edge, (x+d, FLOOR+.163, z+.055), (.050, .326, .074), angle)
        m.box(p['steel'], (x+d, FLOOR+.034, z-.025), (.072, .057, .344))
    if pilot:
        for sx in (-1, 1):
            rounded_box(m, edge, (x+sx*.229, FLOOR+.563, z-.034), (.061, .082, .339), .023)
            tube(m, p['trim'], [(x+sx*.082, FLOOR+1.085, z+.220),
                                (x+sx*.105, FLOOR+.849, z+.167), (x+sx*.023, FLOOR+.631, z+.122)], .018, 8)
        rounded_box(m, p['fabric'], (x, FLOOR+.631, z+.106), (.067, .055, .029), .013)
        rounded_box(m, cloth, (x, FLOOR+1.094, z+.227), (.25, .143, .095), .038)
    else:
        rounded_box(m, p['orange'], (x+.100, FLOOR+1.064, z+.310), (.027, .063, .023), .008)
        rounded_box(m, p['trim'], (x, FLOOR+.737, z+.271), (.287, .265, .035), .014)
        rounded_box(m, edge, (x, FLOOR+.706, z+.293), (.253, .181, .020), .009)
        rounded_box(m, p['steel'], (x, FLOOR+.820, z+.294), (.061, .018, .020), .007)


def _cabin(m, p):
    _floor(m, p, CABIN_FRONT, CABIN_REAR)
    first = ROW_Z[0]
    row_model = m.part('CabinRow01', (0., FLOOR, first))
    for x in (-1.257, -.773, .237, .724, 1.211):
        _seat(row_model, p, x, first)
    for x in (-1.49, -1.016, -.532, .0, .480, .968, 1.437):
        rounded_box(row_model, p['seat_shell'], (x, FLOOR+.574, first-.027), (.052, .078, .326), .019)
        m.beam(p['steel'], (x, FLOOR+.449, first+.143), (x, FLOOR+.542, first+.104), .034)
    for row, z in enumerate(ROW_Z[1:], 2):
        m.instance(f'CabinRow{row:02}', 'CabinRow01', (0., FLOOR, z))

    bin_outline = ((.713, 5.312), (.770, 5.387), (.901, 5.390), (1.027, 5.314),
                   (1.143, 5.248), (1.245, 5.102), (1.212, 5.040), (.997, 5.042),
                   (.803, 5.096), (.731, 5.180))
    for side in (-1, 1):
        for i in range(6):
            a = first-.42+i*2.739
            b = a+2.704
            m.profile(p['interior'], [(side*x, y) for x, y in bin_outline], a, b)
            for z in (a+.40, a+1.27, a+2.18):
                rounded_box(m, p['trim'], (side*.734, 5.218, z), (.056, .076, .252), .024)
                rounded_box(m, p['fabric'], (side*.704, 5.218, z), (.022, .029, .152), .009)
        tube(m, p['trim'], [(side*.771, 5.101, first-.43), (side*.771, 5.101, ROW_Z[-1]+.65)], .041, 10)
        tube(m, p['soft'], [(side*.749, 5.078, first-.405), (side*.749, 5.078, ROW_Z[-1]+.625)], .022, 10)

    for z, facing in ((-9.78, 1), (8.57, -1)):
        for side in (-1, 1):
            x = side*1.00
            rounded_box(m, p['interior'], (x, FLOOR+.771, z), (.578, 1.535, .613), .048)
            rounded_box(m, p['trim'], (x, FLOOR+.843, z+.304*facing), (.486, 1.136, .043), .026)
            for h in (.48, .85, 1.216):
                rounded_box(m, p['steel'], (x, FLOOR+h, z+.326*facing), (.415, .341, .028), .012)
                rounded_box(m, p['fabric'], (x-side*.134, FLOOR+h+.102, z+.348*facing), (.101, .028, .021), .008)
        rounded_box(m, p['orange'], (0, 5.385, z), (.307, .095, .097), .024)
        rounded_box(m, p['soft'], (0, 5.384, z+.043*facing), (.181, .038, .017), .007)
    _bulkhead(m, p, CABIN_REAR-.013, .053, 'trim')
    _bulkhead(m, p, CABIN_FRONT+.011, .053, 'interior')
    for z, side in ((CABIN_FRONT+.046, 1), (CABIN_REAR-.059, -1)):
        rounded_box(m, p['fabric'], (-.25, 4.47, z), (.69, 1.836, .041), .026)
        rounded_box(m, p['trim'], (-.25, 4.52, z+side*.021), (.587, 1.727, .021), .010)
        rounded_box(m, p['steel'], (.003, 4.430, z+side*.037), (.081, .054, .029), .008)


def _flight_deck(m, p):
    _floor(m, p, -13.74, CABIN_FRONT-.025)
    # Keep the instrument recess enclosed below the front panes.
    fore = -13.559
    rises = _steps(FLOOR-.035, 4.515, 8)
    lining = [(_interior_width(fore, h, .065), h) for h in rises]
    m.profile(p['trim'], lining+[(-x, y) for x, y in reversed(lining)], fore-.049, fore+.040)
    zs = samples(-13.74, CABIN_FRONT+.033, .135)
    threshold = samples(COCKPIT_END, CABIN_FRONT+.033, .062)
    for side in (-1, 1):
        _shell_strip(m, p['trim'], side, zs, -.41, SIDE_LOW, 12, -.087, True)
        _shell_strip(m, p['interior'], side, threshold, SIDE_LOW, SIDE_HIGH, FRAME_STEPS, -.087, True)
        _shell_strip(m, p['interior'], side, threshold, SIDE_HIGH, pi/2, FRAME_STEPS, -.087, True)
        _seat(m, p, side*.55, -11.394, True)
        rounded_box(m, p['trim'], (side*1.142, FLOOR+.541, -11.926), (.276, .263, 1.073), .034)
        rounded_box(m, p['black'], (side*1.080, FLOOR+.674, -11.95), (.194, .039, .681), .016)
        tube(m, p['steel'], [(side*1.117, 4.185, -11.956), (side*1.103, 4.318, -11.965),
                              (side*1.086, 4.371, -12.025)], .027, 12)
        rounded_box(m, p['joint'], (side*1.086, 4.382, -12.017), (.068, .081, .103), .021)
        ellipsoid(m, p['orange'], (side*1.069, 4.412, -11.981), (.017, .014, .014), 14, 8)
        for dx in (-.128, .125):
            pedal = side*.546+dx
            m.beam(p['steel'], (pedal, FLOOR+.073, -12.466), (pedal, FLOOR+.190, -12.515), .048)
            rounded_box(m, p['black'], (pedal, FLOOR+.211, -12.502), (.138, .192, .077), .023)
            for dy in (-.049, 0, .049):
                m.box(p['steel'], (pedal, FLOOR+.211+dy, -12.458), (.102, .017, .019))

    rounded_box(m, p['trim'], (0, FLOOR+.357, -12.022), (.344, .676, 1.187), .053)
    rounded_box(m, p['black'], (0, FLOOR+.709, -12.025), (.295, .050, 1.108), .021)
    for x, z in ((-.085, -12.035), (.079, -12.057)):
        tube(m, p['steel'], [(x, 4.254, z), (x, 4.367, z-.032), (x, 4.437, z-.089)], .024, 10)
        rounded_box(m, p['leather'], (x, 4.451, z-.101), (.090, .065, .116), .025)
    for i in range(5):
        z = -11.74+.057*i
        for x in (-.092, -.034, .032, .088):
            rounded_box(m, p['trim'], (x, FLOOR+.735, z), (.035, .013, .031), .005)

    def board(x, v, depth=0):
        return x, 4.177+.609*v, -12.587-.389*v+.134*x*x+depth

    def facing(x, _):
        return unit((-.268*x, .389/.609, 1.))

    def patch(key, x0, v0, x1, v1, depth):
        coords = [[(x, v0), (x, v1)] for x in samples(x0, x1, .069)]
        _sheet(m, p[key], [[board(*q, depth) for q in r] for r in coords], (0, 0, 0),
               [[facing(*q) for q in r] for r in coords])

    def stroke(key, points, width, offset=.038):
        _ribbon(m, p[key], board, facing, points, width, offset, step=.052)

    glyphs = dict(zip('0123456789ADFGHILNPRSTV-', (
        '75557', '26227', '71747', '71717', '55711', '74717', '74757', '71111', '75757', '75717',
        '25755', '65556', '74644', '34553', '55755', '72227', '44447', '57775', '65644', '65655', '34216', '72222',
        '55552', '00700')))

    def label(text, center, top, size=.007, color='fabric', depth=.052):
        left = center-(len(text)*4-1)*size*.5
        for i, char in enumerate(text):
            for row, digit in enumerate(glyphs.get(char, '')):
                for col in range(3):
                    if int(digit) & (4>>col):
                        x = left+(i*4+col)*size
                        v = top-row*size*1.50
                        patch(color, x, v-size*1.14, x+size*.81, v, depth)

    patch('leather', -1.123, -.075, 1.123, 1.036, -.003)
    for sgn in (-1, 1):
        xx = sgn*1.119
        _sheet(m, p['trim'], [[board(xx, v, 0), board(xx, v, -.181)] for v in _steps(-.075, 1.036, 8)], (sgn, 0, 0))
    upper = [x for x in _steps(-1.119, 1.119, 24)]
    _sheet(m, p['leather'], [[board(x, 1.036, .015), add(board(x*.966, 1.04, -.216), (0, .067, 0))]
                             for x in upper], (0, 1, 0))
    tube(m, p['joint'], [board(x, 1.041, .063) for x in upper], .035, 10)

    for x, primary in ((-.795, True), (-.421, False), (.421, False), (.795, True)):
        patch('black', x-.173, .238, x+.173, .803, .019)
        patch('screen', x-.137, .296, x+.137, .761, .027)
        for j in range(5):
            xx = x-.136+.066*j
            patch('trim', xx, .261, xx+.035, .282, .036)
        if primary:
            patch('blue', x-.091, .518, x+.091, .739, .036)
            patch('ochre', x-.091, .321, x+.091, .518, .036)
            stroke('soft', [(x-.093, .518), (x+.093, .518)], .008, .041)
            for j in range(5):
                v = .376+.063*j
                tick = .046 if j%2 else .029
                stroke('fabric', [(x-tick, v), (x-.021, v)], .005, .044)
                stroke('fabric', [(x+.021, v), (x+tick, v)], .005, .044)
                stroke('mint', [(x-.126, v+.032), (x-.107, v+.032)], .005, .045)
                stroke('mint', [(x+.108, v+.013), (x+.127, v+.013)], .006, .045)
            stroke('soft', [(x-.034, .475), (x-.017, .475), (x, .492), (x+.017, .475), (x+.034, .475)], .008, .049)
            label('SPD', x-.117, .724, .0028, 'mint')
            label('ALT', x+.115, .724, .0028, 'mint')
            label('000', x-.116, .550, .00265)
            label('140', x+.112, .548, .00265)
            label('PFD', x, .789, .00425, 'fabric')
            for col in (-1, 1):
                stroke('fabric', [(x+col*.116, .474), (x+col*.116, .411)], .005, .045)
        else:
            for r in (.059, .102, .146):
                arc = [(x+r*.82*cos(t), .402+r*1.6*sin(t)) for t in _steps(.145*pi, .85*pi, 18)]
                stroke('blue', arc, .007)
            route = [(x-.021, .346), (x-.010, .433), (x+.021, .552), (x+.084, .638), (x+.097, .703)]
            stroke('mint', route, .012)
            patch('soft', x-.013, .337, x+.016, .365, .046)
            for dx, v in ((-.070, .474), (-.038, .575), (.027, .572), (.077, .655)):
                stroke('blue', [(x+dx-.008, v), (x+dx, v+.012), (x+dx+.008, v)], .005, .048)
            label('NAV', x-.067, .736, .0042, 'mint')
            label('27', x+.076, .737, .0040, 'fabric')
            label('HDG', x, .786, .0041)

    patch('black', -.222, .150, .222, .819, .021)
    patch('screen', -.168, .518, .168, .750, .029)
    patch('screen', -.146, .238, .146, .459, .029)
    for i in range(5):
        x = -.120+i*.059
        patch('mint', x, .553, x+.028, .629+.016*(i%3), .043)
        patch('blue', x, .320, x+.033, .347, .043)
        patch('orange', x, .229, x+.024, .256, .044)
    label('N1', -.100, .712, .0047, 'mint')
    label('N1', .103, .712, .0047, 'mint')
    label('L  R', .002, .406, .0048)
    for x in (-.992, -.218, .219, .993):
        for v in (.403, .519, .636):
            q = board(x, v, .051)
            tube(m, p['steel'], [q, add(q, (.0, .012, .015))], .022, 10)
    for x in (-.471, -.147, .155, .475):
        for dx in (-.063, 0, .062):
            patch('mint', x+dx-.017, .905, x+dx+.017, .934, .030)
    for text, x in (('IAS', -.48), ('HDG', -.16), ('ALT', .148), ('NAV', .468)):
        label(text, x, .883, .0049)

    rounded_box(m, p['trim'], (0, 5.467, -11.926), (.546, .103, .733), .038)
    rounded_box(m, p['black'], (0, 5.408, -11.929), (.463, .039, .619), .014)
    for i in range(6):
        for x in (-.132, 0., .132):
            rounded_box(m, p['soft' if i in (0, 4) and x else 'trim'], (x, 5.381, -12.165+.092*i),
                        (.054, .024, .036), .008)
    rounded_box(m, p['interior'], (-.252, 4.464, CABIN_FRONT-.048), (.690, 1.837, .040), .023)
    rounded_box(m, p['trim'], (-.247, 4.515, CABIN_FRONT-.072), (.595, 1.712, .024), .012)


def build(m):
    p = _materials(m)
    _fuselage(m, p)
    _body_stencils(m, p)
    for side in (-1, 1):
        _wing(m, p, side)
        _engine(m, p, side)
    _tail(m, p)
    _gear(m, p)
    _cabin(m, p)
    _flight_deck(m, p)
