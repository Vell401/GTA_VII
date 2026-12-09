"""Palisade R9, Luma Bay's open water search and survey RIB.

The centre of the plan is on the design waterline. The lines of the rigid
bottom are indexed by Z, the inflatable collar by distance around either
half of the bow. Both sets of offsets are in metres.
"""
from bisect import bisect_right
from functools import lru_cache
from math import atan2, cos, degrees, dist, pi, sin, sqrt, tau

from architecture.geometry import cross, normalized, subtract
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Palisade R9"
CATEGORY = "Катера"
SOLE = .306
DECK_PROBE = (-.43, SOLE, -1.72)
DETAIL_VIEW = ((-.91, 1.99, 1.29), (.19, 1.18, -.56))


def _box(x, z, width, length, bottom, top, yaw=0.):
    return ((x, (bottom+top)/2, z), (width, top-bottom, length), yaw)


# The centre console is slightly offset. The strip to port runs continuously
# from the stern working deck to the bow locker.
COLLIDERS = [
    _box(0, -4.00, .35, .43, .23, .735),
    _box(0, -3.62, .83, .40, -.03, .698),
    _box(0, -3.23, 1.24, .38, -.10, .662),
    _box(0, -2.78, 1.57, .54, -.20, .628),
    _box(0, -2.38, 1.67, .26, -.20, .454),
    _box(0, -1.80, 1.99, .90, -.22, SOLE),
    _box(0, .66, 2.23, 4.03, -.25, SOLE),
    _box(0, 2.97, 2.20, .60, -.20, .252),
    _box(0, .32, .62, 5.70, -.445, -.16),
    _box(.25, -.64, .89, 1.14, SOLE, 1.315),
    _box(.41, .56, .411, .57, SOLE, .845),
    _box(-.09, .81, .395, .56, SOLE, .841),
    _box(.22, 1.81, .365, .68, SOLE, .858),
    _box(0, 2.70, 1.36, .12, SOLE, .632),
    _box(0, 3.18, 1.80, .105, .238, .585),
]
for _hand in (-1, 1):
    COLLIDERS.extend((
        _box(_hand*.84, -2.96, .39, 1.04, .20, .742, _hand*22),
        _box(_hand*1.17, -1.88, .40, 1.27, .14, .684, _hand*10),
        _box(_hand*1.37, .48, .46, 3.57, .098, .658, _hand*1.2),
        _box(_hand*1.30, 2.87, .43, 1.23, .098, .630, -_hand*3.2),
        _box(_hand*.916, 2.96, .43, .61, SOLE, .607),
    ))


# z, gunwale breadth and height, outer chine breadth and height, keel.
_HULL = (
    (-4.238, .018, .811, .007, .535, .382),
    (-4.04, .257, .770, .095, .288, .138),
    (-3.72, .575, .716, .292, .139, -.084),
    (-3.28, .811, .651, .502, .049, -.265),
    (-2.71, 1.011, .571, .743, -.029, -.419),
    (-2.00, 1.183, .499, .938, -.076, -.510),
    (-1.04, 1.286, .470, 1.069, -.083, -.552),
    ( .36, 1.331, .464, 1.141, -.069, -.541),
    (1.62, 1.319, .466, 1.140, -.059, -.502),
    (2.65, 1.280, .472, 1.088, -.056, -.461),
    (3.23, 1.244, .492, 1.051, -.058, -.444),
)

# half-run around the collar, x, y, z, horizontal and vertical radii.
_COLLAR = (
    ( .00, .000, .808, -4.041, .280, .246),
    ( .21, .207, .801, -4.015, .281, .248),
    ( .52, .482, .765, -3.877, .285, .255),
    ( .94, .759, .696, -3.576, .296, .269),
    (1.46, .985, .610, -3.116, .310, .281),
    (2.05, 1.144, .530, -2.555, .326, .295),
    (2.76, 1.268, .459, -1.853, .336, .303),
    (3.58, 1.340, .409, -1.034, .340, .312),
    (4.62, 1.373, .388, .005, .338, .314),
    (5.70, 1.374, .378, 1.085, .332, .309),
    (6.84, 1.342, .375, 2.225, .325, .302),
    (7.77, 1.293, .383, 3.154, .314, .292),
    (8.10, 1.269, .387, 3.483, .300, .277),
    (8.38, 1.249, .397, 3.762, .204, .199),
    (8.59, 1.235, .412, 3.970, .084, .087),
    (8.69, 1.230, .420, 4.070, .025, .030),
)


def _lines(stations, flat_start=()):
    """Monotone Hermite interpolation keeps transoms sharp and tube lines fair."""
    at = [row[0] for row in stations]
    slopes = []
    for k in range(1, len(stations[0])):
        secants = [(b[k]-a[k])/(b[0]-a[0]) for a, b in zip(stations, stations[1:])]
        column = [0. if k in flat_start else secants[0]]
        for i, (left, right) in enumerate(zip(secants, secants[1:]), 1):
            before, after = at[i]-at[i-1], at[i+1]-at[i]
            w, v = 2*after+before, after+2*before
            column.append((w+v)/(w/left+v/right) if left*right > 0 else 0.)
        slopes.append(column+[secants[-1]])

    @lru_cache(maxsize=2048)
    def sample(s):
        i = min(max(0, bisect_right(at, s)-1), len(at)-2)
        ds = at[i+1]-at[i]
        t = (s-at[i])/ds
        return tuple((1+2*t)*(1-t)**2*stations[i][k] + t*t*(3-2*t)*stations[i+1][k]
                     + ds*t*(1-t)**2*slopes[k-1][i] + ds*t*t*(t-1)*slopes[k-1][i+1]
                     for k in range(1, len(stations[0])))
    return sample


_hull_at = _lines(_HULL)
_tube_at = _lines(_COLLAR, (2, 3, 4, 5))


def _lin(a, b, n):
    return [a+(b-a)*i/n for i in range(n+1)]


def _offset(p, n, distance):
    return tuple(x+y*distance for x, y in zip(p, n))


def _mix(a, b, f):
    return tuple(x+(y-x)*f for x, y in zip(a, b))


def _dot(a, b):
    return sum(x*y for x, y in zip(a, b))


def _frame(center, u, v, n, x, y, h=0.):
    return tuple(c + i*x + j*y + k*h for c, i, j, k in zip(center, u, v, n))


def _face(m, mat, points, outward, normals=None, uvs=None):
    p, q, r = points[:3]
    if _dot(cross(subtract(q, p), subtract(r, p)), outward) < 0:
        points = points[::-1]
        normals = normals[::-1] if normals is not None else None
        uvs = uvs[::-1] if uvs is not None else None
    m._face(mat, points, normals=normals, uvs=uvs)


def _grid(m, mat, us, vs, point, hand=1, normal=None, uv=None):
    """A smooth two-parameter patch. Hand selects the parameter winding."""
    rows = []
    for u in us:
        row = []
        for v in vs:
            p = point(u, v)
            if normal is None:
                du = subtract(point(u+.0001, v), point(u-.0001, v))
                dv = subtract(point(u, v+.0001), point(u, v-.0001))
                n = normalized(cross(normalized(du), normalized(dv)))
                n = tuple(x*hand for x in n)
            else:
                n = normal(u, v)
            row.append((p, n, uv(u, v) if uv else None))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for j in range(len(vs)-1):
            quad = (a[j], b[j], b[j+1], a[j+1])
            points, normals, coords = zip(*quad)
            _face(m, mat, points, normals[0], normals, coords if uv else None)


def _capsule_profile(half_width, fore, aft, radius, divisions=4):
    """Rounded XZ footprint, travelling from starboard aft toward port."""
    r = min(radius, half_width*.985, (aft-fore)*.492)
    corners = ((half_width-r, aft-r, 0), (-half_width+r, aft-r, pi/2),
               (-half_width+r, fore+r, pi), (half_width-r, fore+r, 1.5*pi))
    return [(x+r*cos(a), z+r*sin(a)) for x, z, start in corners
            for a in _lin(start, start+pi/2, divisions)]


def _skin(m, mat, rings, caps=True):
    """Loft horizontal counterclockwise XZ rings, welding normals around the corners."""
    count = len(rings[0])
    normals = []
    for k, ring in enumerate(rings):
        previous, following = rings[max(0, k-1)], rings[min(len(rings)-1, k+1)]
        row = []
        for i, point in enumerate(ring):
            speeds = [normalized(subtract(point, ring[i-1])),
                      normalized(subtract(ring[(i+1)%count], point))]
            around = tuple(a+b for a, b in zip(*speeds))
            a = normalized(subtract(point, previous[i]))
            b = normalized(subtract(following[i], point))
            along = tuple(i+j for i, j in zip(a, b)) if a and b else a or b
            row.append(normalized(cross(along, around)))
        normals.append(row)
    for k, (bottom, top) in enumerate(zip(rings, rings[1:])):
        for i in range(count):
            j = (i+1)%count
            ns = (normals[k][i], normals[k+1][i], normals[k+1][j], normals[k][j])
            _face(m, mat, (bottom[i], top[i], top[j], bottom[j]), ns[0], ns)
    if caps:
        for ring, sign in ((rings[0], -1), (rings[-1], 1)):
            mid = tuple(sum(axis)/count for axis in zip(*ring))
            for i, point in enumerate(ring):
                _face(m, mat, (mid, point, ring[(i+1)%count]), (0, sign, 0))


def _mould(m, mat, x, levels, divisions=4):
    rings = [[(x+u, y, v) for u, v in _capsule_profile(width, fore, aft, rad, divisions)]
             for y, width, fore, aft, rad in levels]
    _skin(m, mat, rings)


def _spindle(m, mat, a, axis, profile, segments=20, caps=True):
    """Lathe about an arbitrary axis, preserving sharp radial shoulders."""
    n = normalized(axis)
    u = normalized(cross((0, 1, 0) if abs(n[1]) < .93 else (1, 0, 0), n))
    v = cross(n, u)
    rays = [tuple(i*cos(t)+j*sin(t) for i, j in zip(u, v)) for t in _lin(0, tau, segments)[:-1]]
    rings = [[_offset(_offset(a, n, h), ray, radius) for ray in rays] for h, radius in profile]
    for k, ((a0, r0), (a1, r1)) in enumerate(zip(profile, profile[1:])):
        ns = [normalized(tuple(ray[i]*(a1-a0)-n[i]*(r1-r0) for i in range(3))) for ray in rays]
        for i in range(segments):
            j = (i+1)%segments
            _face(m, mat, (rings[k][i], rings[k][j], rings[k+1][j], rings[k+1][i]), ns[i],
                  (ns[i], ns[j], ns[j], ns[i]))
    if caps:
        for k, sign in ((0, -1), (-1, 1)):
            center = _offset(a, n, profile[k][0])
            for i in range(segments):
                _face(m, mat, (center, rings[k][i], rings[k][(i+1)%segments]), tuple(d*sign for d in n))


def _soft_bend(points, trim=.055, steps=4):
    result = [points[0]]
    for a, b, c in zip(points, points[1:], points[2:]):
        corner = min(trim, .43*dist(a, b), .43*dist(b, c))
        start = _offset(b, normalized(subtract(a, b)), corner)
        end = _offset(b, normalized(subtract(c, b)), corner)
        for t in _lin(0, 1, steps):
            result.append(_mix(_mix(start, b, t), _mix(b, end, t), t))
    return result + [points[-1]]


def _palette(m):
    return {
        "gel": m.mat("Palisade oyster gelcoat", "#e0e0cb", .285, .045),
        "bottom": m.mat("Palisade petrol barrier coat", "#354b55", .49, .04),
        "collar": m.mat("Blue slate CSM laminate", "#546c7b", .69),
        "belly": m.mat("Graphite CSM backing", "#3b4e56", .77),
        "tape": m.mat("Blue grey vulcanised doublers", "#415764", .68),
        "rubber": m.mat("Charcoal moulded EPDM", "#273337", .72),
        "graphite": m.mat("Satin basalt powder coat", "#36454c", .39, .32),
        "steel": m.mat("Bead blasted marine aluminium", "#afbec1", .315, .76),
        "bright": m.mat("Polished stainless fittings", "#d3d9d4", .205, .88),
        "orange": m.mat("California poppy signal orange", "#e7823c", .49, .045),
        "rope": m.mat("Ochre braided throw line", "#dca64f", .84),
        "sole": m.mat("Mist grey deck moulding", "#bcc6b9", .615, .035),
        "mat": m.mat("Sage moulded non-slip rubber", "#889a96", .87),
        "groove": m.mat("Recesses in moulded traction pads", "#6f8280", .89),
        "upholstery": m.mat("Ink blue closed cell upholstery", "#394c59", .63),
        "insert": m.mat("Storm grey textured seat panels", "#718996", .78),
        "cowl": m.mat("Atlantic blue engine enamel", "#344d5c", .228, .24),
        "glass": m.mat("Curved sea glass windscreen", "#98c8cb", .115, .085, alpha=.28),
        "display": m.mat("Sea green plotter glass", "#294f54", .215, .105, emission=.09),
        "dial": m.mat("Dark instrument enamel", "#233335", .335, .11),
        "legend": m.mat("Reflective mist instrument markings", "#d6dfcb", .43, .075, emission=.13),
        "chart": m.mat("Chart backlight and soundings", "#87bdac", .44, emission=.27),
        "red": m.mat("Port ruby navigation lens", "#dc4643", .155, .065, emission=.47),
        "green": m.mat("Starboard green navigation lens", "#38bf84", .16, .055, emission=.46),
        "lamp": m.mat("White work and masthead lens", "#f0e2b9", .15, .12, emission=.45),
    }


def _chine(z, f, hand):
    _, _, width, chine_y, keel = _hull_at(z)
    rake = .195 * max(0., (1-(z+4.238)/1.8))**3
    return (hand*width*f, keel+(chine_y-keel)*(f+.13*f*(1-f)), z+rake*(1-f))


def _topsides(z, v, hand):
    width, gunwale, chine, cy, _ = _hull_at(z)
    return (hand*(chine+(width-chine)*(v+.115*sin(pi*v))), cy+(gunwale-cy)*v, z)


def _hull(m, p):
    rows = sorted(set(_lin(_HULL[0][0], _HULL[-1][0], 38)+[r[0] for r in _HULL]))
    for hand in (-1, 1):
        bottom = lambda z, f: _chine(z, f, hand)
        side = lambda z, v: _topsides(z, v, hand)
        _grid(m, p["bottom"], rows, _lin(0, 1, 5), bottom, -hand)
        for lo, hi, key in ((0., .20, "bottom"), (.20, .237, "orange"), (.237, 1., "gel")):
            _grid(m, p[key], rows, _lin(lo, hi, 4 if key == "gel" else 2), side, -hand)

        # Hard chines shed spray in three steps. Each runner fades into the
        # forward bottom and ends square against the back of the transom.
        for fraction, start, breadth in ((.40, -2.45, .042), (.72, -3.02, .050), (.965, -3.54, .046)):
            def rail(z, k):
                extent = min(1., max(.0001, (z-start+.02)/.75))
                x, y, zz = bottom(z, fraction+k*breadth*extent)
                return x, y-.0015*extent-max(0., 1-abs(k))*.037*extent, zz
            rr = _lin(start, 3.23, 26)
            for a, b in ((-1., 0.), (0., 1.)):
                _grid(m, p["bottom"], rr, (a, b), rail, -hand)

        # Recessed inner face of the cockpit joins the tube-to-hull flange.
        def inner(z, v):
            width, gunwale, *_ = _hull_at(z)
            return hand*width*(.896+.104*v), SOLE+(gunwale-SOLE)*v, z
        _grid(m, p["sole"], _lin(-2.52, 3.23, 32), (0., 1.), inner, hand)

    width, sy, chine, cy, ky = _hull_at(3.23)
    transom = [(-width, sy, 3.23), (width, sy, 3.23), (chine, cy, 3.23),
               (0, ky, 3.23), (-chine, cy, 3.23)]
    for a, b in zip(transom, transom[1:]+transom[:1]):
        _face(m, p["gel"], ((0, .19, 3.23), a, b), (0, 0, 1))
    _face(m, p["gel"], (_topsides(-4.238, 1, 1), _topsides(-4.238, 0, 1),
                         _topsides(-4.238, 0, -1), _topsides(-4.238, 1, -1)), (0, 0, -1))
    _face(m, p["bottom"], (_topsides(-4.238, 0, 1), _chine(-4.238, 0, 1),
                            _topsides(-4.238, 0, -1)), (0, 0, -1))


@lru_cache(maxsize=2048)
def _collar_frame(s):
    x, y, z, rh, rv = _tube_at(s)
    dx, _, dz, *_ = subtract(_tube_at(s+.0001), _tube_at(s-.0001))
    length = sqrt(dx*dx+dz*dz)
    return x, y, z, rh, rv, dz/length, -dx/length


def _collar_point(s, angle, hand, lift=0.):
    x, y, z, rh, rv, nx, nz = _collar_frame(s)
    radius = (rh+lift)*cos(angle)
    return hand*(x+radius*nx), y+(rv+lift)*sin(angle), z+radius*nz


def _collar_normal(s, angle, hand):
    _, _, _, rh, rv, nx, nz = _collar_frame(s)
    return normalized((hand*nx*cos(angle)/rh, sin(angle)/rv, nz*cos(angle)/rh))


def _collars(m, p):
    # Closely spaced stations go around the nose and the sharp cone shoulder.
    # Midships, where all three offsets are almost straight, two bays suffice.
    density=(4,4,4,4,3,3,3,3,2,2,2,2,3,3,2)
    rows=[0.]
    for a,b,n in zip(_COLLAR,_COLLAR[1:],density):
        rows.extend(_lin(a[0],b[0],n)[1:])
    for hand in (-1, 1):
        def skin(s, t):
            return _collar_point(s, t, hand)
        for a, b, key, steps in ((-.36, 2.65, "collar", 15), (2.65, tau-.36, "belly", 15)):
            _grid(m, p[key], rows, _lin(a,b,steps), skin, -hand)
        end = _collar_point(8.69, 0, hand)
        xyz = _tube_at(8.69)[:3]
        xyz = (hand*xyz[0], *xyz[1:])
        for a, b in zip(_lin(0,tau,28), _lin(0,tau,28)[1:]):
            _face(m, p["rubber"], (xyz, skin(8.69, a), skin(8.69, b)), (0, 0, 1))

        # Welded seam tapes follow the complete perimeter of each air chamber.
        for s in (1.03, 2.55, 3.64, 5.50, 7.16, 8.03, 8.52):
            width = .048 if s < 8 else .037
            offsets = ((-1, .001), (-.80, .008), (.77, .008), (1, .001))
            for (a, ha), (b, hb) in zip(offsets, offsets[1:]):
                def band(u, v):
                    return _collar_point(s+u*width, v, hand, ha+(hb-ha)*(u-a)/(b-a))
                _grid(m, p["tape"] if s < 8.52 else p["orange"], (a, b), _lin(0, tau, 28), band, -hand)

        # The rubbing strake is a mounted extrusion with raised upper and
        # lower lips. It wraps around the nose and dies out on each aft cone.
        extrusion = ((-.258,.003), (-.220,.019), (-.172,.026), (-.119,.022),
                     (-.087,.012), (.069,.013), (.107,.023), (.155,.026), (.203,.008))
        for (a, ha), (b, hb) in zip(extrusion, extrusion[1:]):
            def rubbing(s, v):
                end_fade = max(.035, min(1., (8.43-s)/.21))
                return _collar_point(s, v*end_fade, hand, (ha+(hb-ha)*(v-a)/(b-a))*end_fade)
            _grid(m, p["rubber"], [s for s in rows if s<8.42]+[8.42], (a, b), rubbing, -hand)

        # Two swept signal flashes; their centres disappear under the real rub rail.
        for at, stripe, key in ((1.38,.228,"orange"), (1.72,.071,"gel"), (6.62,.105,"orange")):
            for a, b in ((-.68, -.251), (.203, 1.15)):
                def sweep(u, t):
                    return _collar_point(at+u*stripe-.24*sin(t),t,hand,.0035)
                _grid(m, p[key], (0., 1.), _lin(a,b,8), sweep, -hand)

        # Handline anchors sit on large vulcanised pads on the collar.
        anchors = (1.37, 2.26, 3.20, 4.10, 5.12, 6.10, 7.00, 7.84)
        for s in anchors:
            def patch(u, t):
                return _collar_point(s+.08*u, 1.22+t*.23*(1-.35*u*u), hand, .010)
            _grid(m, p["tape"], _lin(-1,1,6), _lin(-1,1,4), patch, -hand)
            tube(m, p["graphite"], [_collar_point(s+d, t, hand, h) for d,t,h in
                                    ((-.039,1.21,.002),(-.029,1.20,.052),(.030,1.20,.052),(.039,1.21,.002))], .009, 8)
        for k, (a, b) in enumerate(zip(anchors, anchors[1:])):
            def line(f):
                sag = sin(pi*f)
                return _collar_point(a+(b-a)*f, 1.20-.38*sag, hand, .026+.012*sag)
            tube(m, p["rubber"], [line(f) for f in _lin(0, 1, 10)], .012, 8)
            tube(m, p["orange"] if k in (0,5) else p["graphite"],
                 [line(f) for f in _lin(.365,.635,5)], .018, 10)

        for s in (2.37, 4.28, 6.93):
            n = _collar_normal(s, 2.05, hand)
            at = _collar_point(s, 2.05, hand, .002)
            _spindle(m,p["tape"],at,n,((-.003,.066),(.007,.061)),20)
            _spindle(m,p["rubber"],at,n,((.007,.036),(.019,.032),(.022,.028)),14)
            tube(m,p["graphite"],[_collar_point(s,2.04,hand,.025),_collar_point(s+.021,2.02,hand,.036),
                                  _collar_point(s+.051,1.97,hand,.011)],.004,6)
        tube(m, p["rope"], [_collar_point(8.46,1.64,hand,.01),
                            (end[0],end[1]+.090,end[2]+.025),(end[0],end[1]+.028,end[2]+.040),
                            _collar_point(8.54,.94,hand,.006)],.009,8)


@lru_cache(maxsize=1)
def _letterfont():
    from PIL import ImageFont
    return ImageFont.load_default(size=96)


def _letter(m, text, color, width, max_height, mapped, subdivisions=8):
    """Print a UV decal onto the host surface, retaining the lettering aspect."""
    font = _letterfont()
    bounds = font.getbbox(text)
    pad = 4
    aspect = (bounds[2]-bounds[0]+2*pad)/(bounds[3]-bounds[1]+2*pad)
    h = min(max_height, width/aspect)
    w = h*aspect
    mat = m.mat("Palisade print "+text, color, .51)
    m.lettering[mat] = (text, font, bounds, pad)
    def point(u, v):
        return mapped((u-.5)*w, (v-.5)*h)
    _grid(m, mat, _lin(0,1,subdivisions), _lin(0,1,3), point, uv=lambda u,v:(u,1-v))


@lru_cache(maxsize=1)
def _instrument_glyphs():
    font=_letterfont()
    chars="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ./:-"
    text=" ".join(chars)
    left,top,right,bottom=font.getbbox(text)
    width,height=right-left+8,bottom-top+8
    glyphs={}
    for i,c in enumerate(chars):
        x=font.getlength(text[:2*i])
        advance=font.getlength(c)
        glyphs[c]=((x-left+3)/width,(x+advance-left+5)/width,(advance+2)/height)
    return (text,font,(left,top,right,bottom),4),glyphs


def _engrave(m,text,height,at):
    """All control labels and compass letters share one UV alphabet."""
    data,glyphs=_instrument_glyphs()
    name=m.mat("Palisade instrument type","#e0e9d7",.54, emission=.13)
    m.lettering[name]=data
    gaps=.028*height
    advance=[height*glyphs[c][2] if c!=" " else .38*height for c in text]
    x=-.5*(sum(advance)+(len(text)-1)*gaps)
    for c,w in zip(text,advance):
        if c!=" ":
            a,b,_=glyphs[c]
            pts=(at(x,-height/2),at(x+w,-height/2),at(x+w,height/2),at(x,height/2))
            m._face(name,pts,uvs=((a,1),(b,1),(b,0),(a,0)))
        x+=w+gaps


def _hull_print(m, p):
    for hand in (-1, 1):
        def place(u, v):
            return _collar_point(4.62-hand*u, .525+v/.28, hand, .0037)
        _letter(m, "PALISADE  R9", "#f0e5c7", 1.24, .144, place, 17)
        def mark(u,v):
            return _collar_point(6.08-hand*u, .515+v/.28, hand, .0037)
        _letter(m, "BAY  09", "#cfdbd6", .44, .078, mark, 8)


def _bow_y(z):
    return .626 + .185*(max(0.,(-2.51-z)/1.728)**1.46)


def _deck(m,p):
    # Forward locker, its low boarding step and the flat, self-bailing sole.
    def fore(z,t):
        return t*_hull_at(z)[0], _bow_y(z), z
    def floor(z,t):
        return t*_hull_at(z)[0]*.897, SOLE, z
    _grid(m,p["gel"],_lin(-4.238,-2.51,25),(-1.,1.),fore)
    _grid(m,p["sole"],_lin(-2.51,2.69,39),(-1.,1.),floor)
    w = _hull_at(-2.51)[0]
    _face(m,p["gel"],((-w,SOLE,-2.51),(w,SOLE,-2.51),(w,.626,-2.51),(-w,.626,-2.51)),(0,0,1))
    m.prism(p["sole"],[(-.84,-2.512),(.84,-2.512),(.813,-2.30),(.75,-2.245),
                       (-.75,-2.245),(-.813,-2.30)], SOLE-.010,.454)
    m.prism(p["mat"],[(-.77,-2.495),(.77,-2.495),(.74,-2.30),(-.74,-2.30)],.454,.460)

    def lid(z,t,offset,width):
        w = _hull_at(z)[0] - .175
        end = min(1., max(.0, min((z+3.782)/.075,(-2.585-z)/.075)))
        return t*(w*width-.045*(1-end)**2), _bow_y(z)+offset, z
    _grid(m,p["rubber"],_lin(-3.782,-2.585,21),(-1.,1.),lambda z,t:lid(z,t,.006,1.))
    _grid(m,p["mat"],_lin(-3.768,-2.602,21),(-1.,1.),lambda z,t:lid(z,t,.012,.977))
    _grid(m,p["tape"],_lin(-3.60,-3.00,10),(-1.,1.),
          lambda z,t: (t*.068,_bow_y(z)+.014,z))
    for hand in (-1,1):
        for z in (-3.47, -2.78):
            x = hand*(_hull_at(z)[0]-.21)
            rounded_box(m,p["steel"],(x,_bow_y(z)+.014,z),(.047,.018,.112),.006)
            tube(m,p["bright"],[(x,_bow_y(z)+.027,z-.037),
                                (x,_bow_y(z)+.027,z+.037)],.009,10)
    latch = (.25,_bow_y(-2.73)+.010,-2.73)
    _spindle(m,p["rubber"],latch,(0,1,0),((0,.052),(.009,.051)),20)
    _spindle(m,p["steel"],latch,(0,1,0),((.009,.037),(.013,.034)),20)
    tube(m,p["graphite"],[(.227,latch[1]+.018,-2.73),(.273,latch[1]+.018,-2.73)],.006,8)

    # A flaked throw line and its bitter end stowed on the forward hatch.
    coil = []
    for t in _lin(0, 4.65*tau, 109):
        r = .061 + .015*t/tau
        z = -2.937 + (r+.067)*sin(t)
        coil.append((-.29+r*cos(t),_bow_y(z)+.026,z))
    tube(m,p["rope"],coil,.0078,7)
    tube(m,p["rope"],_soft_bend([coil[-1],(-.484,.693,-3.09),(-.529,.705,-3.22),
                                  (-.48,.718,-3.36)],.07),.0078,7)

    # A glass-reinforced forepeak saddle follows the top of the bow tube
    # and lands on the locker rather than spanning the cockpit on a block.
    saddle=((-4.279,.104,.936),(-4.206,.165,1.008),(-4.117,.190,1.048),
            (-4.037,.203,1.061),(-3.961,.201,1.049),(-3.881,.190,1.010),
            (-3.800,.170,.944),(-3.724,.147,.832),(-3.686,.118,.777))
    for a,b in zip(saddle,saddle[1:]):
        za,wa,ya=a
        zb,wb,yb=b
        top=((-wa,ya,za),(wa,ya,za),(wb,yb,zb),(-wb,yb,zb))
        _face(m,p["graphite"],top,(0,1,0))
        for hand in (-1,1):
            _face(m,p["rubber"],((hand*wa,ya-.035,za),(hand*wa,ya,za),
                                  (hand*wb,yb,zb),(hand*wb,yb-.035,zb)),(hand,0,0))
    for x in (-.092,.092):
        m.beam(p["steel"],(x,1.061,-4.050),(x*.80,1.075,-4.267),.021,.061)
    _spindle(m,p["bright"],(-.093,1.074,-4.243),(1,0,0),((0.,.019),(.186,.019)),16)
    _spindle(m,p["rubber"],(-.073,1.074,-4.243),(1,0,0),((0,.036),(.038,.025),(.106,.025),(.146,.036)),18)
    _cleat(m,p,0.,1.050,-3.988)

    for hand in (-1,1):
        x = hand*.897
        _traction(m,p,x, .07, .287,4.52)
    _traction(m,p,0.,-1.785,1.35,.692)
    _traction(m,p,0.,2.324,1.35,.506)
    for z in (-1.453,2.57):
        for x in (-.515,.515):
            _spindle(m,p["steel"],(x,SOLE+.003,z),(0,1,0),((0.,.024),(.006,.021)),12)
    # Transverse grating at the sides of the bulkhead, each above its own
    # through-hull scupper. Drain slots have a visible recessed black floor.
    for hand in (-1,1):
        x=hand*.776
        rounded_box(m,p["steel"],(x,SOLE+.009,2.566),(.174,.017,.19),.008)
        for i in range(-2,3):
            rounded_box(m,p["rubber"],(x,SOLE+.018,2.566+.029*i),(.137,.004,.014),.0018)

    _mould(m,p["gel"],0.,((.278,.719,2.626,2.783,.045),(.598,.711,2.628,2.786,.039),
                           (.641,.691,2.646,2.769,.040)),3)
    m.box(p["sole"],(0,.229,3.008),(1.72,.045,.505))
    _mould(m,p["gel"],0.,((.246,1.11,3.123,3.246,.037),(.54,1.045,3.125,3.260,.034),
                           (.597,.995,3.140,3.246,.027)),3)
    for hand in (-1,1):
        x = hand*.955
        _mould(m,p["gel"],x,((.274,.278,2.63,3.228,.054),(.568,.275,2.666,3.242,.062),
                              (.609,.246,2.688,3.22,.058)),3)
        _traction(m,p,x,2.95,.329,.461,.609)
        _cleat(m,p,hand*1.03,.612,3.14)


def _cleat(m,p,x,y,z):
    rounded_box(m,p["steel"],(x,y+.009,z),(.075,.019,.170),.008)
    for fore in (-1,1):
        tube(m,p["bright"],_soft_bend([(x,y+.013,z+fore*.044),(x,y+.066,z+fore*.054),
                                      (x,y+.083,z+fore*.111),(x,y+.090,z+fore*.131)],.018,3),.015,10)
    tube(m,p["bright"],[(x,y+.068,z-.074),(x,y+.068,z+.074)],.017,10)


def _traction(m,p,x,z,width,length,y=SOLE):
    # The grooves are moulded channels in individual removable EVA sheets.
    rim = _capsule_profile(width/2,z-length/2,z+length/2,min(.053,width*.16),4)
    m.prism(p["mat"],[(x+u,v) for u,v in rim],y+.001,y+.009)
    count = max(3,round(length/.127))
    for i in range(count):
        pos = z+length*((i+.5)/count-.5)
        for hand in (-1,1):
            u0, u1 = hand*width*.049, hand*(width*.5-.032)
            sweep = min(.041,length*.05)
            q = [(x+u0,y+.0098,pos-sweep),(x+u1,y+.0098,pos+.011),
                 (x+u1,y+.0098,pos+.018),(x+u0,y+.0098,pos-sweep+.007)]
            _face(m,p["groove"],q,(0,1,0))


_CX = .25
_RIGHT = (1., 0., 0.)
_PANEL_UP = (0., sqrt(.5), -sqrt(.5))
_PANEL_N = cross(_RIGHT, _PANEL_UP)
_PANEL_ORIGIN = (_CX, 1.193, -.158)


def _plate(m,mat,center,right,up,width,height,radius,thick=0.):
    n = cross(right,up)
    segments=4 if radius>.025 else 2 if radius>.008 else 1
    outline = _capsule_profile(width*.5,-height*.5,height*.5,radius,segments)
    front = [_frame(center,right,up,n,x,y,thick) for x,y in outline]
    middle = _offset(center,n,thick)
    for i,point in enumerate(front):
        j=(i+1)%len(front)
        m.tri(mat,middle,point,front[j])
        if thick:
            a,b = _offset(point,n,-thick),_offset(front[j],n,-thick)
            _face(m,mat,(a,b,front[j],point),subtract(_mix(point,front[j],.5),middle))


def _panel(x,y,d=0.):
    return _frame(_PANEL_ORIGIN,_RIGHT,_PANEL_UP,_PANEL_N,x,y,d)


def _console(m,p):
    _mould(m,p["graphite"],_CX,((.306,.448,-1.240,-.132,.101),(.331,.485,-1.272,-.10,.109),
                                (.361,.480,-1.267,-.105,.107)))
    _mould(m,p["gel"],_CX,((.347,.476,-1.26,-.111,.107),(.380,.487,-1.275,-.107,.11),
                           (.453,.480,-1.272,-.13,.105),(.495,.447,-1.255,-.188,.10),
                           (.583,.449,-1.264,-.184,.100),(.659,.459,-1.28,-.132,.108),
                           (.89,.484,-1.277,-.051,.095),(1.01,.497,-1.246,.025,.077),
                           (1.318,.509,-1.194,-.283,.072),(1.363,.503,-1.175,-.328,.071)))
    _mould(m,p["graphite"],_CX,((1.355,.500,-1.177,-.319,.072),(1.373,.519,-1.188,-.328,.079),
                                (1.399,.514,-1.181,-.344,.081)))
    _mould(m,p["gel"],_CX,((1.395,.504,-1.171,-.346,.077),(1.410,.477,-1.146,-.366,.078)))

    # Port and starboard embossed recesses with a tapered signal tab and a
    # three-louvre return. The forward face has a separate weather hatch.
    for hand in (-1,1):
        right=(0,0,-hand)
        up=(0,1,0)
        side=(_CX+hand*.474,.805,-.708)
        _plate(m,p["tape"],side,right,up,.683,.163,.043,.007)
        _plate(m,p["graphite"],_offset(side,(hand,0,0),.007),right,up,.655,.139,.034,.003)
        for i in range(4):
            c=(side[0]+hand*.010,.804,-.779+i*.058)
            _plate(m,p["rubber"],c,right,up,.019,.082,.008,.003)
        stripe = [(side[0]+hand*.012,y,z) for z,y in ((-.953,.748),(-.851,.748),(-.900,.861),(-1.003,.861))]
        _face(m,p["orange"],stripe,(hand,0,0))
        ends=[(_CX+hand*.452,.627,-.666),(_CX+hand*.483,.647,-.646),
              (_CX+hand*.484,.647,-.309),(_CX+hand*.450,.620,-.286)]
        tube(m,p["steel"],_soft_bend(ends,.022,3),.015,10)
    front=(_CX,.866,-1.286)
    _plate(m,p["tape"],front,(-1,0,0),(0,1,0),.654,.348,.052,.009)
    _plate(m,p["sole"],_offset(front,(0,0,-1),.01),(-1,0,0),(0,1,0),.629,.328,.050,.007)
    for h in (-1,1):
        _plate(m,p["steel"],(_CX+h*.23,.983,-1.305),(-1,0,0),(0,1,0),.041,.033,.005,.005)
    _letter(m,"R9  /  RESPONSE","#435a65",.419,.055,
            lambda x,y:(_CX-x,.85+y,-1.305),4)
    _windscreen(m,p)
    _helm(m,p)
    _compass_and_radio(m,p)


def _glass_point(s,v,hand):
    if s <= 1:
        angle = s*pi/2
        x = .490*sin(angle)
        z = -1.139+.211*(1-cos(angle))**2
        rise = .509-.021*s*s
        rake = .196-.016*s*s
    else:
        run = s-1
        x = .490-.013*run*run
        z = -.928+.497*run
        rise = .488-.342*run**1.3
        rake = .180-.087*run
    return _CX+hand*(x-.013*s*v),1.401+rise*v,z+rake*v


def _windscreen(m,p):
    for hand in (-1,1):
        for lo,hi,bays in ((0.,1.,18),(1.,2.,11)):
            _grid(m,p["glass"],_lin(lo,hi,bays),_lin(0.,1.,4),
                  lambda s,v: _glass_point(s,v,hand), -hand)
        run=_lin(0,1,18)+_lin(1,2,12)[1:]
        tube(m,p["rubber"],[_glass_point(s,0,hand) for s in run],.015,8)
        tube(m,p["tape"],[_glass_point(s,1,hand) for s in run],.0042,7)
        tube(m,p["tape"],[_glass_point(2,v,hand) for v in (0.,1.)],.0042,7)
        for s in (.40,1.16,1.81):
            at=_glass_point(s,.048,hand)
            ellipsoid(m,p["steel"],(at[0]+hand*.007,at[1],at[2]-.008),(.014,.014,.011),10,5)

    def guard(s,hand):
        x,y,z = _glass_point(s,1.,hand)
        arc = min(1.,s)*pi/2
        return x+hand*.042*sin(arc),y+.041,z-.042*cos(arc)
    rail = [guard(s,-1) for s in _lin(2.,0.,28)] + [guard(s,1) for s in _lin(0.,2.,28)[1:]]
    for hand in (-1,1):
        x,y,z=guard(2,hand)
        base=(_CX+hand*.482,1.303,z+.090)
        collar=(base[0],1.348,base[2]-.012)
        leg=[base,collar,(x,y-.025,z+.018)]
        rail = leg+rail if hand==-1 else rail+leg[::-1]
        top = guard(.83,hand)
        x,y,z=_glass_point(.83,0.,hand)
        tube(m,p["steel"],_soft_bend([(x+hand*.032,y-.004,z-.031),
                                     (x+hand*.046,y+.035,z-.033),top],.031,4),.012,10)
    tube(m,p["bright"],rail,.018,12)
    def wiped(s,v,depth):
        x,y,z=_glass_point(abs(s),v,-1 if s < 0 else 1)
        return x,y,z-depth
    anchor=wiped(-.19,.075,.016)
    _spindle(m,p["graphite"],anchor,(0,0,-1),((-.010,.024),(.011,.024)),16)
    tube(m,p["graphite"],[anchor,wiped(-.21,.17,.025),wiped(-.58,.59,.022)],.007,8)
    tube(m,p["rubber"],[wiped(s,.59+.49*(s+.58),.014) for s in _lin(-.89,-.29,12)],.008,8)


def _helm(m,p):
    face=lambda x,y,d: _panel(x,y,d)
    def panel_plate(mat,x,y,w,h,r,d,thick=0.):
        _plate(m,p[mat],face(x,y,d),_RIGHT,_PANEL_UP,w,h,r,thick)
    panel_plate("rubber",0,0,.900,.407,.034,.006,.007)
    panel_plate("graphite",0,0,.886,.395,.030,.013,.004)
    for x in (-.413,.414):
        for y in (-.164,.165):
            _spindle(m,p["steel"],face(x,y,.017),_PANEL_N,((0,.009),(.003,.008)),8)

    # Flush-mounted chart plotter with shore wash, channel, course and fix.
    px, py = -.195, .037
    panel_plate("rubber",px,py,.385,.239,.020,.018,.012)
    panel_plate("display",px-.008,py+.005,.322,.180,.008,.030,.001)
    map_x, map_y = px-.008, py+.005
    def screen(u,v,d=.034):
        return face(map_x+u,map_y+v,d)
    coast = [(-.155,-.083),(-.100,-.083),(-.106,-.054),(-.071,-.042),(-.079,-.027),
             (-.051,.001),(-.061,.014),(-.087,.019),(-.079,.044),(-.095,.055),
             (-.088,.083),(-.155,.083)]
    for a,b in zip(coast[1:-2],coast[2:-1]):
        bottom,top=(min(a[1],b[1]),max(a[1],b[1]))
        if top>bottom:
            pts=[screen(-.155,a[1]),screen(*a),screen(*b),screen(-.155,b[1])]
            _face(m,p["chart"],pts,_PANEL_N)
    for y in (-.051,-.003,.048):
        _face(m,p["tape"],[screen(-.040,y),screen(.151,y),screen(.151,y+.0017),screen(-.040,y+.0017)],_PANEL_N)
    route=[(-.025,-.072),(-.015,-.029),(.010,-.017),(.016,.017),(.056,.045),(.073,.073)]
    tube(m,p["rope"],[screen(x,y,.036) for x,y in route],.0018,6)
    _face(m,p["legend"],[screen(.008,-.017,.039),screen(.014,.002,.039),screen(.001,-.012,.039)],_PANEL_N)
    for x in (-.040,.038,.113):
        _face(m,p["tape"],[screen(x,-.081),screen(x+.0015,-.081),screen(x+.0015,.079),screen(x,.079)],_PANEL_N)
    for i in range(4):
        panel_plate("rubber",px+.165,py+.060-i*.040,.017,.024,.004,.03,.004)
    panel_plate("chart",px+.165,py+.057,.009,.002,.0008,.0345)
    _engrave(m,"19.8 M",.015,lambda u,v:screen(.099+u,.061+v,.036))
    _engrave(m,"0.3 NM",.009,lambda u,v:screen(.105+u,-.064+v,.036))

    for i,(x,y,r,needle) in enumerate(((.086,.066,.079,2.38),(.253,.087,.055,.93))):
        mount=face(x,y,.018)
        _spindle(m,p["steel"],mount,_PANEL_N,((0.,r),(.006,r),(.011,r-.006)),28)
        _spindle(m,p["dial"],mount,_PANEL_N,((.011,r-.005),(.013,r-.008)),28)
        for t in range(11):
            angle=1.27*pi-t*(1.55*pi/10)
            length = r*(.19 if t%2==0 else .10)
            a=(x+(r-.012)*cos(angle),y+(r-.012)*sin(angle))
            b=(a[0]-length*cos(angle),a[1]-length*sin(angle))
            tube(m,p["orange"] if t>=9 else p["legend"],[face(*a,.032),face(*b,.032)],.0019 if t%2==0 else .0012,5)
        tube(m,p["orange"],[face(x-.012*cos(needle),y-.012*sin(needle),.036),
                            face(x+(r-.022)*cos(needle),y+(r-.022)*sin(needle),.036)],.0026,7)
        _spindle(m,p["steel"],face(x,y,.034),_PANEL_N,((0,.006),(.003,.006)),10)
        for j,c in enumerate("02468" if i==0 else "EHF"):
            t=1.27*pi-j*(1.55*pi/(4 if i==0 else 2))
            cx,cy=x+.67*r*cos(t),y+.67*r*sin(t)
            _engrave(m,c,.012 if i==0 else .009,lambda u,v:face(cx+u,cy+v,.0334))
        _engrave(m,"RPM" if i==0 else "FUEL",.009,
                 lambda u,v:face(x+u,y-.027+v,.0333))
    for i in range(5):
        x=-.335+i*.062
        panel_plate("rubber",x,-.128,.045,.054,.007,.018,.008)
        panel_plate("graphite",x,-.125,.037,.041,.005,.027,.003)
        panel_plate("chart" if i in (0,2) else "legend",x,-.114,.016,.003,.001,.0305)
        _engrave(m,("NAV","DECK","HORN","PUMP","AUX")[i],.009,
                 lambda u,v:face(x+u,-.167+v,.0182))
    _wheel(m,p)
    _throttles(m,p)


def _wheel(m,p):
    axis=normalized((0,.58,.815))
    right=(1,0,0)
    up=cross(axis,right)
    base=(_CX+.119,.995,.012)
    _spindle(m,p["graphite"],base,axis,((-.021,.083),(.009,.096),(.022,.089),
                                         (.031,.058),(.108,.047),(.124,.041)),28)
    ring=_offset(base,axis,.155)
    def at(x,y,h):
        return _frame(ring,right,up,axis,x,y,h)
    tube(m,p["rubber"],[at(.145*cos(t),.145*sin(t),0.) for t in _lin(0,tau,45)[:-1]],.015,10,True)
    for angle in (.19*pi,.83*pi,1.51*pi):
        # Stamped, dished spokes: a tapered web with a folded return on the back edge.
        def spoke(r,k,h):
            w=.026-.013*(r-.033)/.106
            return at(r*cos(angle)-k*w*sin(angle),r*sin(angle)+k*w*cos(angle),h-.042*(1-(r-.033)/.11))
        front = [spoke(.034,-1,.003),spoke(.137,-1,.003),spoke(.137,1,.003),spoke(.034,1,.003)]
        back=[_offset(q,axis,-.007) for q in front]
        _face(m,p["steel"],front,axis)
        _face(m,p["steel"],back,tuple(-q for q in axis))
        for i in range(4):
            j=(i+1)%4
            m.quad(p["steel"],front[i],front[j],back[j],back[i])
    _spindle(m,p["graphite"],_offset(ring,axis,-.048),axis,((0,.046),(.029,.046),(.039,.038)),22)
    _spindle(m,p["steel"],_offset(ring,axis,-.048),axis,((.039,.026),(.042,.025)),20)
    for a,b in ((-.32,.18),(pi-.18,pi+.32)):
        tube(m,p["upholstery"],[at(.145*cos(t),.145*sin(t),0.) for t in _lin(a,b,10)],.018,10)


def _throttles(m,p):
    x,z = _CX+.415,-.008
    _mould(m,p["graphite"],x,((.896,.074,z-.120,z+.065,.041),(.947,.086,z-.126,z+.074,.043),
                             (1.009,.076,z-.114,z+.059,.042),(1.033,.056,z-.088,z+.039,.033)),3)
    for i in (-1,1):
        xx=x+i*.034
        rounded_box(m,p["rubber"],(xx,1.033,z-.025),(.024,.009,.100),.004)
        tube(m,p["steel"],_soft_bend([(xx,1.032,z+.016),(xx,1.080,z-.003),(xx,1.123,z-.047)],.014),.009,10)
        ellipsoid(m,p["rubber"],(xx,1.131,z-.056),(.024,.020,.034),18,8)
        if i==1:
            ellipsoid(m,p["orange"],(xx+.020,1.130,z-.055),(.005,.010,.013),10,6)
    # Kill switch and a coiled tether, mounted below the binnacle.
    _spindle(m,p["rubber"],(_CX+.246,.899,-.037),(0,0,1),((0.,.024),(.016,.020)),16)
    path=[(_CX+.246+.012*cos(t),.891-.169*t/(tau*4.5),-.014+.012*sin(t)) for t in _lin(0,tau*4.5,50)]
    tube(m,p["orange"],path,.0038,6)


def _compass_and_radio(m,p):
    at=(_CX+.109,1.410,-.851)
    _spindle(m,p["graphite"],at,(0,1,0),((0.,.087),(.010,.087),(.018,.077),(.047,.063)),22)
    _spindle(m,p["dial"],at,(0,1,0),((.045,.065),(.051,.064),(.068,.045)),24)
    for i in range(16):
        theta=tau*i/16
        x,z=at[0]+.049*cos(theta),at[2]+.049*sin(theta)
        tube(m,p["orange"] if i==12 else p["legend"],
             [(x,1.479,z),(x+.009*cos(theta),1.471,z+.009*sin(theta))],.0017,5)
    for i,c in enumerate("ESWN"):
        angle=tau*i/4
        x,z=at[0]+.033*cos(angle),at[2]+.033*sin(angle)
        _engrave(m,c,.013,lambda u,v:(x+u,1.480,z-v))
    ellipsoid(m,p["glass"],(at[0],1.463,at[2]),(.063,.052,.063),24,10)
    _plate(m,p["rubber"],(_CX-.185,1.410,-.762),_RIGHT,(0,0,-1),.213,.229,.024,.006)
    for i in range(4):
        z=-.813+i*.034
        tube(m,p["graphite"],[(_CX-.260,1.416,z),(_CX-.110,1.416,z)],.0027,6)

    vhf=(_CX-.067,.801,-.060)
    up=normalized((0,1,.25))
    n=cross(_RIGHT,up)
    def radio(u,v,h):
        return _frame(vhf,_RIGHT,up,n,u,v,h)
    _plate(m,p["rubber"],vhf,_RIGHT,up,.253,.111,.012,.014)
    _plate(m,p["graphite"],radio(0,0,.014),_RIGHT,up,.239,.099,.009,.005)
    _plate(m,p["display"],radio(-.039,.010,.0195),_RIGHT,up,.120,.052,.005,.002)
    _engrave(m,"CH 16",.028,lambda u,v:radio(-.038+u,.011+v,.0228))
    for i in range(3):
        _plate(m,p["dial"],radio(-.077+i*.038,-.030,.020),_RIGHT,up,.028,.012,.003,.002)
    _spindle(m,p["rubber"],radio(.075,.008,.020),n,((0,.027),(.017,.026),(.024,.022)),16)
    tube(m,p["legend"],[radio(.075,.018,.045),radio(.075,.026,.045)],.0019,5)
    # The handset hangs beside the set. Its slack coil is clear of the wheel.
    mic=radio(-.177,.006,.008)
    _plate(m,p["rubber"],mic,_RIGHT,up,.063,.104,.019,.023)
    for i in range(4):
        _plate(m,p["graphite"],radio(-.177,.011+i*.007,.032),_RIGHT,up,.038,.003,.001,.001)
    cable=[radio(-.177,-.038,.017)]
    for t in _lin(0,1,41):
        du,dv=.071,-.031*pi*cos(pi*t)
        run=sqrt(du*du+dv*dv)
        turn=tau*5*t
        around=.0064*cos(turn)
        cable.append(radio(-.170+du*t-dv*around/run,-.067-.031*sin(pi*t)+du*around/run,
                           .014+.0064*sin(turn)))
    cable.append(radio(-.095,-.047,.015))
    tube(m,p["rubber"],cable,.0023,6)


def _damper(m,p,base,top):
    axial=normalized(subtract(top,base))
    length=dist(base,top)
    span=normalized(cross((1,0,0),axial))
    second=cross(axial,span)
    _spindle(m,p["graphite"],base,axial,((.006,.029),(.037,.038),(.051,.031),
                                        (.164,.025),(.171,.021)),12)
    _spindle(m,p["bright"],base,axial,((.169,.012),(length-.017,.012)),12)
    helix=[]
    for t in _lin(0,1,39):
        a=tau*(4.5*t+.12)
        height=.051+(length-.102)*t
        helix.append(_frame(base,span,second,axial,.032*cos(a),.032*sin(a),height))
    tube(m,p["orange"],helix,.005,7)
    _spindle(m,p["graphite"],base,axial,((length-.055,.035),(length-.045,.036),
                                        (length-.027,.019),(length-.006,.019)),12)


def _perimeter(nu,nv):
    return ([(1,v) for v in _lin(-1,1,nv)[:-1]]+
            [(u,1) for u in _lin(1,-1,nu)[:-1]]+
            [(-1,v) for v in _lin(1,-1,nv)[:-1]]+
            [(u,-1) for u in _lin(-1,1,nu)[:-1]])


def _seat_cushion(m,p,x,z,width,length,jockey):
    def top(u,v):
        half = width*(.887+.099*v+.11*cos(.5*pi*v))
        pinched = (.018 if jockey else .029)*max(0.,-v)*u
        xx = x+u*half-pinched
        zz = z+length*v-.041*(1-u*u)*max(0.,-v)**3-.042*u*u*max(0.,v)**3
        yy = .847+.032*abs(u)**2.4+.024*v*v+.013*v
        return xx, yy, zz
    boundary=_perimeter(8,9)
    rings=[]
    for scale,dy in ((.918,-.092),(.974,-.073),(1.018,-.045),(1.010,-.018),(1.,0.)):
        ring=[]
        for u,v in boundary:
            xx, yy, zz = top(u,v)
            ring.append((x+(xx-x)*scale,yy+dy,z+(zz-z)*scale))
        rings.append(ring)
    _skin(m,p["upholstery"],rings,False)
    for i,point in enumerate(rings[0]):
        _face(m,p["rubber"],((x,.757,z),point,rings[0][(i+1)%len(boundary)]),(0,-1,0))
    for a,b,key,count in ((-1,-.72,"upholstery",3),(-.72,.72,"insert",8),(.72,1.,"upholstery",3)):
        _grid(m,p[key],_lin(a,b,count),_lin(-1,1,10),top,-1)
    for hand in (-1,1):
        tube(m,p["tape"],[top(hand*.719,v) for v in _lin(-.96,.89,13)],.0045,7)


def _chair_back(m,p,x,z,width,length,role):
    height={"helm":.477,"nav":.49,"jockey":.365}[role]
    def front(u,v):
        w=width*(.93+.125*sin(pi*v)-.18*v)
        return (x+u*w,.842+v*height-.030*u*u*max(0.,v)**3,
                z+length*.80+.094*v+.010*cos(tau*v)-u*u*(.072+.035*sin(pi*v)))
    def rear(u,v):
        xx,yy,zz=front(u,v)
        return xx,yy,zz+.041+.032*sin(pi*v)*(1-.3*u*u)
    for a,b,key,divs in ((-1,-.734,"upholstery",3),(-.734,.734,"insert",8),(.734,1.,"upholstery",3)):
        _grid(m,p[key],_lin(a,b,divs),_lin(0.,1.,10),front,-1)
    _grid(m,p["graphite"],_lin(-1,1,10),_lin(0,1,8),rear)
    bounds = [(u,(v+1)/2) for u,v in _perimeter(8,8)]
    for (u0,v0),(u1,v1) in zip(bounds,bounds[1:]+bounds[:1]):
        facing=(u0,(v0-.5)*2,-.08)
        a,b,c,d=front(u0,v0),front(u1,v1),rear(u1,v1),rear(u0,v0)
        _face(m,p["upholstery"],(a,b,c,d),facing)
    for hand in (-1,1):
        tube(m,p["orange"] if role=="helm" else p["tape"],
             [front(.735*hand,v) for v in _lin(.07,.96,12)],.0041,6)
    if role=="helm":
        head_y=front(0,1)[1]
        for hand in (-1,1):
            tube(m,p["bright"],[(x+hand*.072,head_y-.012,z+length*.80+.124),
                                (x+hand*.072,head_y+.080,z+length*.80+.136)],.008,10)
        _mould(m,p["upholstery"],x,((head_y+.052,.123,z+.271,z+.363,.038),
                                   (head_y+.068,.147,z+.256,z+.373,.045),
                                   (head_y+.140,.143,z+.266,z+.381,.043),
                                   (head_y+.158,.125,z+.274,z+.376,.038)),3)
    else:
        y=front(0, .73)[1]
        zz=rear(0,.73)[2]
        tube(m,p["bright"],_soft_bend([(x-.123,y,zz-.025),(x-.122,y+.008,zz+.075),
                                      (x+.122,y+.008,zz+.075),(x+.123,y,zz-.025)],.034,4),.012,10)


def _seat(m,p,x,z,role):
    jockey=role=="jockey"
    width,length=(.169,.315) if jockey else (.204,.261)
    rounded_box(m,p["graphite"],(x,.326,z),(.294,.032,.394),.012)
    rounded_box(m,p["steel"],(x,.352,z),(.246,.031,.331),.011)
    rounded_box(m,p["graphite"],(x,.728,z+.005),(.256,.052,.346),.014)
    for hand in (-1,1):
        side=x+hand*.097
        for za,zb in ((-.122,.102),(.112,-.087)):
            m.beam(p["steel"] if za<0 else p["graphite"],(side,.373,z+za),
                   (side,.711,z+zb),.030,.035)
            for y,zz in ((.389,z+za),(.694,z+zb)):
                _spindle(m,p["graphite"],(side,y,zz),(hand,0,0),((.008,.022),(.021,.019)),12)
        for dz in (-.135,.135):
            _spindle(m,p["steel"],(x+hand*.122,.343,z+dz),(0,1,0),((0,.012),(.007,.010)),8)
    _damper(m,p,(x-.030,.383,z+.111),(x-.030,.709,z-.111))
    _mould(m,p["graphite"],x,((.746,width*.69,z-length*.81,z+length*.78,.086),
                             (.765,width*.86,z-length*.93,z+length*.88,.087),
                             (.802,width*.88,z-length*.95,z+length*.91,.091)),3)
    _seat_cushion(m,p,x,z,width,length,jockey)
    _chair_back(m,p,x,z,width,length,role)
    if jockey:
        path=[(x-.115,.346,z-.144),(x-.128,.785,z-.209),(x-.131,.958,z-.291),
              (x+.131,.958,z-.291),(x+.128,.785,z-.209),(x+.115,.346,z-.144)]
        tube(m,p["steel"],_soft_bend(path,.046,4),.017,10)
        tube(m,p["rubber"],[(x-.093,.958,z-.291),(x+.093,.958,z-.291)],.021,10)
    else:
        foot=[(x-.11,.453,z-.12),(x-.153,.442,z-.296),(x-.139,.430,z-.348),
              (x+.139,.430,z-.348),(x+.153,.442,z-.296),(x+.11,.453,z-.12)]
        tube(m,p["graphite"],_soft_bend(foot,.019,3),.015,9)


_COWL = (
    (.680,.225,3.407,4.049,.135),(.703,.245,3.386,4.061,.144),
    (.773,.256,3.366,4.086,.146),(.871,.262,3.372,4.100,.147),
    (1.045,.261,3.398,4.096,.142),(1.144,.249,3.424,4.085,.137),
    (1.221,.240,3.464,4.059,.123),(1.269,.215,3.494,4.034,.112),
    (1.298,.180,3.529,3.996,.102),(1.315,.096,3.600,3.935,.075),
)
_cowl_at = _lines(_COWL)


def _cowl_surface(x,hand,z,y,lift=0.):
    w,fore,aft,r = _cowl_at(y)
    tail = max(0.,fore+r-z,z-(aft-r))
    side = w-r+sqrt(max(.00001,r*r-tail*tail))
    return x+hand*(side+lift),y,z


def _outboard(m,p,x,rotation):
    # A two-piece painted cowl with a drip mould, blade-shaped side intakes,
    # bayonet latches and a crown handle.
    _mould(m,p["graphite"],x,((.490,.138,3.462,3.971,.109),(.527,.165,3.444,3.989,.115),
                             (.578,.207,3.423,4.018,.126),(.648,.227,3.405,4.046,.135),
                             (.677,.227,3.408,4.049,.130)),4)
    _mould(m,p["rubber"],x,((.667,.230,3.401,4.053,.133),(.687,.230,3.401,4.054,.133)),4)
    _mould(m,p["cowl"],x,_COWL,6)
    for hand in (-1,1):
        def place(u,v):
            return _cowl_surface(x,hand,3.755-hand*u,.953+v,.0028)
        _letter(m,"210","#dce2d5",.191,.094,place,5)
        def stripe(u,v):
            z=4.019-.529*u-.027*v
            y=.839+.071*u+.022*v
            return _cowl_surface(x,hand,z,y,.0032)
        _grid(m,p["orange"],_lin(0,1,16),(0.,1.),stripe,hand)
        for i in range(4):
            def vent(u,v):
                z=3.905+i*.033-.014*u+.010*v
                y=1.062+.083*u+.014*v
                return _cowl_surface(x,hand,z,y,.0033)
            _grid(m,p["rubber"],_lin(0,1,4),(0.,1.),vent,hand)
        xx=x+hand*.221
        rounded_box(m,p["steel"],(xx,.641,3.811),(.014,.064,.045),.006)
        rounded_box(m,p["rubber"],(xx+hand*.007,.655,3.811),(.011,.026,.031),.005)
    tube(m,p["graphite"],_soft_bend([(x-.071,1.295,3.892),(x-.069,1.323,3.889),
                                    (x+.069,1.323,3.889),(x+.071,1.295,3.892)],.015,3),.008,8)
    for i in range(4):
        at=(x,1.014+i*.038,4.098-i*.002)
        _plate(m,p["rubber"],at,(1,0,0),(0,1,0),.193-i*.008,.018,.006,.0035)

    # Cast transom bracket, paired trim rams and steering knuckle.
    _mould(m,p["steel"],x,((.126,.161,3.218,3.298,.025),(.522,.166,3.218,3.311,.029),
                          (.598,.153,3.222,3.314,.028)),3)
    for hand in (-1,1):
        xx=x+hand*.119
        cheek=[(xx,.219,3.274),(xx,.288,3.357),(xx,.531,3.475)]
        tube(m,p["graphite"],cheek,.034,12)
        a=(xx,.192,3.292)
        b=(xx,.476,3.504)
        axis=normalized(subtract(b,a))
        length=dist(a,b)
        _spindle(m,p["graphite"],a,axis,((0.,.022),(.032,.030),(.172,.027),(.181,.022)),12)
        _spindle(m,p["bright"],a,axis,((.181,.012),(length,.012)),12)
        for y in (.212,.509):
            _spindle(m,p["graphite"],(xx,y,3.303),(0,0,1),((0.,.018),(.012,.017)),6)
    _spindle(m,p["graphite"],(x-.177,.536,3.397),(1,0,0),((0.,.036),(.354,.036)),18)
    _spindle(m,p["steel"],(x,.197,3.492),(0,.98,.17),((0.,.040),(.330,.047),(.382,.064)),18)

    # Foil sections on the leg and skeg. The rounded forward edge
    # transitions to a thinner trailing edge all the way down the casting.
    _foil(m,p["graphite"],x,((-.441,.060,3.574,3.992),(-.342,.073,3.563,4.008),
                            (-.253,.079,3.554,3.981),(-.101,.086,3.533,3.944),
                            (.187,.110,3.475,3.946),(.369,.126,3.450,3.996),
                            (.521,.145,3.447,3.998)))
    _mould(m,p["cowl"],x,((-.324,.179,3.501,4.125,.103),(-.307,.188,3.486,4.142,.110),
                          (-.297,.166,3.512,4.131,.098)),3)
    _mould(m,p["graphite"],x,((-.162,.100,3.535,4.071,.058),(-.148,.111,3.528,4.075,.064),
                             (-.140,.100,3.540,4.068,.060)),3)
    for hand in (-1,1):
        for i in range(4):
            z=3.678+i*.041
            tube(m,p["rubber"],[(x+hand*.079,-.251,z),(x+hand*.083,-.195,z+.006)],.008,7)
    axis=(0,0,1)
    hub_y=-.486
    _spindle(m,p["cowl"],(x,hub_y,3.435),axis,
             ((0,.009),(.049,.034),(.134,.063),(.240,.079),(.361,.084),(.478,.073),(.562,.063)),22)
    _foil(m,p["cowl"],x,((-.821,.006,3.873,3.925),(-.788,.013,3.847,3.942),
                         (-.687,.019,3.765,3.946),(-.567,.028,3.699,3.963),
                         (-.524,.027,3.675,3.962)))
    _propeller(m,p,x,hub_y,rotation)

    # Sealed cable pass-through and steering hoses leave room between the engines.
    centre_side = 1 if x<0 else -1
    tail=x+centre_side*.093
    loom=[(tail,.435,3.125),(tail,.487,3.199),(x+centre_side*.174,.616,3.251),
          (x+centre_side*.211,.635,3.413),(x+centre_side*.173,.572,3.535)]
    tube(m,p["rubber"],_soft_bend(loom,.068,4),.024,10)
    for k in range(4):
        a=_mix(loom[0],loom[1],k*.23)
        _spindle(m,p["graphite"],a,subtract(loom[1],loom[0]),((0.,.029),(.009,.029)),10)


def _foil(m,mat,x,sections):
    rings=[]
    for y,w,fore,aft in sections:
        ring=[]
        for t in _lin(0,tau,22)[:-1]:
            chord=(1+sin(t))*.5
            ring.append((x+w*cos(t)*(1.26-.66*chord),y,fore+(aft-fore)*chord))
        rings.append(ring)
    _skin(m,mat,rings)


def _propeller(m,p,x,y,hand):
    z=4.0
    _spindle(m,p["steel"],(x,y,z),(0,0,1),
             ((-.017,.051),(.009,.061),(.031,.067),(.149,.061),(.204,.071),(.214,.071)),26,False)
    # The hollow exhaust hub has an inward-facing wall and a visible nut.
    for i in range(26):
        a,b = tau*i/26,tau*(i+1)/26
        def bore(t,r,h):
            return x+r*cos(t),y+r*sin(t),z+h
        _face(m,p["steel"],(bore(a,.071,.214),bore(b,.071,.214),bore(b,.056,.214),
                             bore(a,.056,.214)),(0,0,1))
        _face(m,p["rubber"],(bore(a,.056,.214),bore(b,.056,.214),bore(b,.048,.161),
                             bore(a,.048,.161)),(-cos(a),-sin(a),0))
    _spindle(m,p["graphite"],(x,y,z),(0,0,1),((.154,.047),(.163,.048)),22)
    _spindle(m,p["bright"],(x,y,z),(0,0,1),((.160,.019),(.196,.017)),6)
    for blade in range(3):
        angle0=tau*blade/3+.26
        def leaf(u,v,side):
            r=.055+.169*u-(.002+.021*u**3)*v*v
            theta=angle0+hand*(.57*u+(.305+.25*sin(pi*u)-.155*u**4)*v)
            thickness=(.0055-.0034*u)*(1-.68*v*v)
            zz=z+.056+.091*u+(.046-.019*u)*v+.010*(1-v*v)*sin(pi*u)+side*thickness
            return x+r*cos(theta),y+r*sin(theta),zz
        us=_lin(0.,1.,9)
        vs=_lin(-1.,1.,6)
        for side in (-1,1):
            _grid(m,p["bright"],us,vs,lambda u,v:leaf(u,v,side),hand*side)
        perimeter=[((u+1)/2,v) for u,v in _perimeter(9,6)]
        for (u0,v0),(u1,v1) in zip(perimeter,perimeter[1:]+perimeter[:1]):
            a,b,c,d=leaf(u0,v0,-1),leaf(u1,v1,-1),leaf(u1,v1,1),leaf(u0,v0,1)
            middle=leaf(.55,.0,0)
            _face(m,p["bright"],(a,b,c,d),subtract(_mix(a,b,.5),middle))


def _steering(m,p):
    for hand in (-1,1):
        x=hand*.449
        m.beam(p["graphite"],(x,.496,3.550),(x-hand*.031,.488,3.412),.035,.023)
        _spindle(m,p["bright"],(x-hand*.026,.484,3.401),(0,1,0),((0.,.026),(.029,.020)),10)
    _spindle(m,p["steel"],(-.426,.506,3.411),(1,0,0),((0,.012),(.852,.012)),16)
    _spindle(m,p["graphite"],(-.202,.506,3.411),(1,0,0),((0,.021),(.018,.030),(.359,.030),(.381,.021)),16)


def _rescue_ring(m,p):
    # The cradle is bolted to the outside of the port A-frame. The grab line
    # bows between four sewn tabs without covering the reflective bands.
    center=(-.992,1.267,2.664)
    right,up,n=(0,0,1),(0,1,0),(-1,0,0)
    radius=.228
    def torus(a,t):
        distance=radius+.058*cos(t)
        return _frame(center,right,up,n,distance*cos(a),distance*sin(a),.045*sin(t))
    for quadrant in range(4):
        a = quadrant*pi/2+.24
        for start,end,key,count in ((a,a+.295,"gel",4),(a+.295,a+pi/2,"orange",12)):
            _grid(m,p[key],_lin(start,end,count),_lin(0,tau,13),torus)
        path=[]
        for f in _lin(0,1,14):
            angle=a+.15+f*pi/2
            rr=radius+.066+.028*sin(pi*f)
            path.append(_frame(center,right,up,n,rr*cos(angle),rr*sin(angle),
                               .005+.005*sin(pi*f)))
        tube(m,p["rope"],path,.0065,7)
    for dz in (-.162,.166):
        base=(-.947,1.252,center[2]+dz)
        m.beam(p["steel"],base,(-.955,1.022,base[2]),.019,.025)
        tube(m,p["graphite"],_soft_bend([(-.935,1.175,base[2]),(-.963,1.087,base[2]),
                                        (-1.040,1.087,base[2]),(-1.047,1.125,base[2])],.017,3),.010,8)
    tube(m,p["tape"],[(-.952,1.466,2.639),(-1.020,1.528,2.638),(-1.039,1.491,2.637),
                       (-1.028,1.435,2.636)],.009,8)


def _rollbar(m,p):
    # Both swept hoops have real shoes, transverse ties and two cast gussets.
    bow_half=[(.947,SOLE+.014,2.186),(.969,.722,2.282),(.898,1.661,2.500),
              (.821,2.090,2.605),(.704,2.200,2.635)]
    aft_half=[(.965,.616,3.008),(.966,.843,2.975),(.904,1.660,2.874),
              (.816,2.040,2.814),(.717,2.136,2.790)]
    for half,mat,r in ((bow_half,"graphite",.035),(aft_half,"steel",.028)):
        path=[(-x,y,z) for x,y,z in half]+list(reversed(half))
        tube(m,p[mat],_soft_bend(path,.075,4),r,12)
    for hand in (-1,1):
        for x,y,z in (bow_half[0],aft_half[0]):
            rounded_box(m,p["steel"],(hand*x,y+.003,z),(.125,.023,.174),.009)
            for dx,dz in ((-.041,-.052),(.041,.052)):
                _spindle(m,p["graphite"],(hand*x+dx,y+.014,z+dz),(0,1,0),
                         ((0,.009),(.004,.008)),8)
        xx=hand
        tube(m,p["graphite"],[(xx*.947,1.245,2.395),(xx*.938,1.245,2.920)],.015,10)
        tube(m,p["steel"],[(xx*.901,1.625,2.488),(xx*.904,1.624,2.877)],.014,10)
        for x,y,z in (bow_half[-1],aft_half[-1]):
            _spindle(m,p["graphite"],(hand*x,y,z),(0,1,0),((-.001,.034),(.019,.028)),14)
        gusset=[(hand*.952,.762,2.298),(hand*.941,1.085,2.369),
                (hand*.939,1.087,2.452),(hand*.951,.823,2.423)]
        _face(m,p["orange"],gusset,(hand,0,0))
        _face(m,p["graphite"],[_offset(v,(-hand,0,0),.007) for v in gusset],(-hand,0,0))
        x=hand*.680
        rounded_box(m,p["graphite"],(x,2.204,2.694),(.129,.057,.194),.024)
        ellipsoid(m,p["red"] if hand<0 else p["green"],(x+hand*.015,2.247,2.685),(.057,.041,.070),20,8)
        _mould(m,p["graphite"],x-hand*.041,((2.228,.010,2.625,2.753,.008),
                                            (2.288,.010,2.639,2.749,.008)),2)
    for x in (-.41,.03,.43):
        tube(m,p["graphite"],[(x,2.205,2.633),(x,2.134,2.792)],.014,10)
    x=.035
    _spindle(m,p["steel"],(x,2.176,2.684),(0,1,0),((0.,.030),(.216,.014),(.230,.030)),16)
    _spindle(m,p["lamp"],(x,2.406,2.684),(0,1,0),((0.,.030),(.045,.030),(.052,.026)),18)
    _spindle(m,p["graphite"],(x,2.457,2.684),(0,1,0),((0,.028),(.009,.027)),16)
    antenna=(.494,2.182,2.700)
    axis=(0,.997,.078)
    _spindle(m,p["graphite"],antenna,axis,((0.,.033),(.028,.030),(.046,.018),
                                         (.093,.015),(.112,.014)),14)
    _spindle(m,p["gel"],antenna,axis,((.109,.011),(.445,.006),(.711,.0035)),12)
    _spindle(m,p["orange"],antenna,axis,((.711,.004),(.734,.004)),8)
    # Forward-facing search lamp: cast housing, polished bezel and recessed face.
    x=-.385
    tube(m,p["graphite"],_soft_bend([(x-.064,2.168,2.670),(x-.065,2.251,2.676),
                                    (x+.065,2.251,2.676),(x+.064,2.168,2.670)],.016,3),.010,9)
    lamp=(x,2.264,2.733)
    ray=(0,-.045,-.999)
    _spindle(m,p["graphite"],lamp,ray,((0.,.034),(.023,.055),(.062,.063),(.105,.063)),22)
    _spindle(m,p["steel"],lamp,ray,((.103,.064),(.112,.064),(.117,.056)),24)
    _spindle(m,p["lamp"],lamp,ray,((.114,.055),(.118,.054)),22)
    for dx in (-.024,0,.024):
        tube(m,p["steel"],[(x+dx,2.214,2.615),(x+dx,2.303,2.611)],.0026,6)
    _rescue_ring(m,p)


def build(m):
    p=_palette(m)
    _hull(m,p)
    _collars(m,p)
    _hull_print(m,p)
    _deck(m,p)
    _console(m,p)
    for x,z,role in ((.41,.56,"helm"),(-.09,.81,"nav"),(.22,1.81,"jockey")):
        _seat(m,p,x,z,role)
    for hand in (-1,1):
        _outboard(m,p,hand*.453,hand)
    _steering(m,p)
    _rollbar(m,p)
