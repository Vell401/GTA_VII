"""Brisa 24, a double-cockpit wooden launch from the coves of Luma Bay.

The lines plan is in metres. Z increases towards the transom, and Y=0 is the
design waterline. The planking, cockpit returns and windshield follow the same
sheer as the topsides.
"""
from bisect import bisect_right
from functools import lru_cache
from math import atan2, cos, dist, pi, sin, sqrt, tau

from architecture.geometry import cross, normalized, subtract
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Brisa 24"
CATEGORY = "Катера"

# Station, sheer half-breadth, sheer height, deck crown, chine half-breadth,
# chine height and keel height. The last two stations roll in above the chine.
LINES = (
    (-3.72, .000, .997, .000, .000, .155, -.027),
    (-3.46, .167, .967, .021, .082, .071, -.132),
    (-3.02, .422, .913, .054, .267, -.011, -.286),
    (-2.47, .688, .841, .075, .491, -.077, -.396),
    (-1.78, .919, .765, .085, .745, -.114, -.464),
    (-.96, 1.080, .700, .083, .958, -.139, -.475),
    ( .06, 1.164, .655, .076, 1.099, -.149, -.442),
    (1.09, 1.186, .634, .073, 1.159, -.149, -.381),
    (2.12, 1.141, .630, .076, 1.161, -.128, -.327),
    (2.96, 1.017, .635, .084, 1.102, -.102, -.287),
    (3.48, .869, .650, .092, .997, -.084, -.264),
)
STEM, TRANSOM = LINES[0][0], LINES[-1][0]
STATIONS = tuple(row[0] for row in LINES)
FRONT_WELL = (-1.02, .61, .184, .826, .951)
AFT_WELL = (.93, 2.065, .182, .933, .868)
ENGINE_BAY = (2.234, 3.275, .105, .768, .702)


def _slopes(column):
    slopes = [(b[column] - a[column]) / (b[0] - a[0]) for a, b in zip(LINES, LINES[1:])]
    result = [slopes[0]]
    for i, (left, right) in enumerate(zip(slopes, slopes[1:]), 1):
        ahead, behind = STATIONS[i+1] - STATIONS[i], STATIONS[i] - STATIONS[i-1]
        a, b = 2*ahead + behind, ahead + 2*behind
        result.append((a+b)/(a/left+b/right) if left*right > 0 else 0.)
    return result + [slopes[-1]]


SLOPES = [_slopes(c) for c in range(1, len(LINES[0]))]


@lru_cache(maxsize=4096)
def _section(z):
    z = min(TRANSOM, max(STEM, z))
    i = min(len(LINES)-2, bisect_right(STATIONS, z)-1)
    span = STATIONS[i+1] - STATIONS[i]
    t = (z-STATIONS[i])/span
    a, b = (1+2*t)*(1-t)**2, t*t*(3-2*t)
    c, d = span*t*(1-t)**2, span*t*t*(t-1)
    return tuple(a*LINES[i][k] + b*LINES[i+1][k] + c*s[i] + d*s[i+1]
                 for k, s in enumerate(SLOPES, 1))


def _rake(z):
    t = (z-STEM)/(TRANSOM-STEM)
    return .537*(1-t)**5 - .144*t**4


def _aft_round(z):
    t = max(0., (z-1.6)/(TRANSOM-1.6))
    return .145*t**3


def _top(z, x):
    width, sheer, crown, *_ = _section(z)
    camber = max(0., 1-(x/width)**2) if width > 1e-8 else 0.
    return x, sheer + crown*camber, z + _aft_round(z)*camber


def _side(z, v, hand):
    width, sheer, _, chine, cy, _ = _section(z)
    t = (z-STEM)/(TRANSOM-STEM)
    belly = width*(.039 + .095*t**3)*sin(pi*v)
    return hand*(chine+(width-chine)*v+belly), cy+(sheer-cy)*v, z+_rake(z)*(1-v)


def _bottom(z, f, hand):
    _, _, _, chine, cy, ky = _section(z)
    t = (z-STEM)/(TRANSOM-STEM)
    return (hand*chine*f, ky+(cy-ky)*f*(1+.17*(1-f)),
            z+_rake(z)+(.155*(1-t)**5+_aft_round(z))*(1-f*f))


def _transom(f, v):
    x, y, z = _side(TRANSOM, v, 1)
    center = 1-f*f
    return x*f, y + _section(TRANSOM)[2]*v**4*center, z+_aft_round(TRANSOM)*center


def _lin(a, b, n):
    return [a + (b-a)*i/n for i in range(n+1)]


def _offset(p, v, amount):
    return tuple(x + y*amount for x, y in zip(p, v))


def _dot(a, b):
    return sum(x*y for x, y in zip(a, b))


def _normal(fn, a, b, hand):
    da = subtract(fn(a+.0003, b), fn(a-.0003, b))
    db = subtract(fn(a, b+.00023), fn(a, b-.00023))
    n = normalized(cross(da, db))
    return tuple(k*hand for k in n) if n else (0., 1., 0.)


def _face(m, mat, vertices):
    # A clipped plank can start at a single point on the curved margin.
    verts = []
    for item in vertices:
        if not verts or dist(verts[-1][0], item[0]) > 1e-8:
            verts.append(item)
    if len(verts) > 2 and dist(verts[0][0], verts[-1][0]) < 1e-8:
        verts.pop()
    if len(verts) < 3:
        return
    p, q, r = (vertex[0] for vertex in verts[:3])
    average = tuple(sum(item[1][k] for item in verts) for k in range(3))
    if _dot(cross(subtract(q, p), subtract(r, p)), average) < 0:
        verts.reverse()
    pts, normals, uv = zip(*verts)
    m._face(mat, pts, uvs=uv if uv[0] is not None else None, normals=normals)


def _grid(m, mat, a_values, b_values, fn, surface_normal, uv=None):
    previous = None
    for a in a_values:
        row = []
        for b in b_values:
            p = fn(a, b)
            row.append((p, surface_normal(a, b), uv(p) if uv else None))
        if previous is not None:
            for j in range(len(row)-1):
                _face(m, mat, (previous[j], row[j], row[j+1], previous[j+1]))
        previous = row


def _top_normal(z, x):
    return _normal(_top, z, x, 1)


def _section_rows(lo, hi, count):
    return sorted(set(_lin(lo, hi, count) + [z for z in STATIONS if lo < z < hi]))


def _materials(m):
    return {
        "gel": m.mat("Pacific turquoise enamel", "#29887f", .215, .105),
        "bottom": m.mat("Deep petrol antifouling", "#254448", .54, .03),
        "boot": m.mat("Buttercream boot topping and inlay", "#eadab2", .31, .035),
        "gold": m.mat("Champagne bronze", "#c89b5c", .25, .71),
        "bronze": m.mat("Manganese bronze underwater gear", "#947645", .34, .71),
        "chrome": m.mat("Buffed marine nickel", "#e0e5df", .17, .88),
        "brushed": m.mat("Bead blasted stainless", "#a9b5b2", .29, .73),
        "black": m.mat("Charcoal nitrile and gaskets", "#2b312f", .65),
        "glass": m.mat("Blue green laminated windscreen", "#b0d8d5", .13, .13, alpha=.26),
        "mahogany": m.mat("Ribbon mahogany amber", "#ab623b", .248, .045, finish="wood"),
        "honey": m.mat("Ribbon mahogany honey leaf", "#ba7448", .255, .045, finish="wood"),
        "redwood": m.mat("Ribbon mahogany russet", "#a05a39", .245, .045, finish="wood"),
        "margin": m.mat("Dark bookmatched covering boards", "#76452d", .212, .035, finish="wood"),
        "teak": m.mat("Scrubbed cockpit teak", "#b78d61", .565, finish="wood"),
        "leather": m.mat("Warm ivory seat leatherette", "#e2d4b8", .57),
        "insert": m.mat("Sea mist upholstery inserts", "#7bb3a7", .63),
        "piping": m.mat("Deep jade welt and carpet binding", "#38675f", .59),
        "liner": m.mat("Sand enamel cockpit liner", "#bcae8c", .52),
        "gauge": m.mat("Dark instrument enamel", "#243738", .275, .12),
        "red": m.mat("Port ruby glass", "#cf4250", .185, .10, emission=.38),
        "green": m.mat("Starboard emerald glass", "#48ba76", .17, .11, emission=.32),
        "signal": m.mat("Vermilion instruments and burgee", "#d76745", .44, .03),
    }


def _hull(m, p):
    rows = _section_rows(STEM, TRANSOM, 48)
    bands = ((0., .16, 3, "bottom"), (.16, .206, 1, "boot"),
             (.206, .219, 1, "gold"), (.219, 1., 9, "gel"))
    for hand in (-1, 1):
        side = lambda z, v: _side(z, v, hand)
        floor = lambda z, r: _bottom(z, r, hand)
        for a, b, count, key in bands:
            _grid(m, p[key], rows, _lin(a, b, count), side, lambda z, v: _normal(side, z, v, -hand))
        _grid(m, p["bottom"], rows, _lin(0, 1, 6), floor, lambda z, r: _normal(floor, z, r, -hand))

        # A two-part sheer rubbing strake leaves a dark bedding line below the nickel.
        tube(m, p["black"], [_side(z, .982, hand) for z in rows], .022, 8)
        tube(m, p["chrome"], [_offset(_side(z, .984, hand), (hand, 0, 0), .008)
                              for z in rows], .016, 10)
        for f in (.45, .73):
            def lift(z, k):
                pt = floor(z, f+.015*k)
                run = (z+2.55)/5.56
                flare = max(0., sin(pi*run))**.45
                return pt[0], pt[1]-.030*(1-abs(k))*flare, pt[2]
            _grid(m, p["bottom"], _lin(-2.55, 3.01, 24), (-1, 0, 1), lift,
                  lambda z, k: _normal(lift, z, k, -hand))

    beam = _lin(-1, 1, 22)
    for a, b, count, key in bands:
        mat = p["margin"] if key == "gel" else p[key]
        _grid(m, mat, beam, _lin(a, b, count), _transom,
              lambda f, v: _normal(_transom, f, v, 1),
              (lambda pt: (pt[1]*1.3, pt[0]/3.5)) if key == "gel" else None)

    def tuck(f, t):
        base = _bottom(TRANSOM, abs(f), -1 if f < 0 else 1)
        edge = _transom(f, 0)
        return tuple(lo+(hi-lo)*t for lo, hi in zip(base, edge))
    _grid(m, p["bottom"], beam, (0, 1), tuck, lambda f, t: (0, 0, 1))
    tube(m, p["chrome"], [_transom(f, .984) for f in beam], .017, 10)

    # The stem band protects the complete run from the forefoot to the deck.
    stem = [_bottom(STEM, r, 1) for r in _lin(0, 1, 5)]
    stem += [_side(STEM, v, 1) for v in _lin(0, 1, 12)[1:]]
    tube(m, p["chrome"], stem, .012, 10)


def _opening(spec, z):
    a, b, radius, wa, wb = spec
    t = min(1., max(0., (z-a)/(b-a)))
    width = wa + (wb-wa)*t
    end = max(0., radius-max(0., min(z-a, b-z)))
    return width-radius+sqrt(max(0., radius*radius-end*end))


def _opening_rows(spec, count=8):
    a, b, r, *_ = spec
    ends = [r*(1-cos(pi*.5*i/7)) for i in range(8)]
    return sorted(set([a+d for d in ends] + [b-d for d in ends] + _lin(a+r, b-r, count)))


def _waterway(z):
    width = _section(z)[0]
    return width - min(.126, .26*width)


def _deck(m, p):
    """Lay the planks into the three apertures and the swept covering boards.

    Each joint occupies its own ribbon of the surface. Both wood and caulk end
    on the same perimeter, including where a board runs out against the stem.
    """
    a, b, c = FRONT_WELL, AFT_WELL, ENGINE_BAY
    spans = ((STEM, a[0], None), (a[0], a[1], a), (a[1], b[0], None),
             (b[0], b[1], b), (b[1], c[0], None), (c[0], c[1], c), (c[1], TRANSOM, None))
    boards = ("mahogany", "honey", "mahogany", "redwood", "honey", "mahogany", "redwood")

    def lay(rows, hand, xlow, xhigh, mat, seed, height=0.):
        old = None
        for z in rows:
            row = []
            for r in (xlow(z), xhigh(z)):
                x = hand*r
                pos = _top(z, x)
                pt = (pos[0], pos[1]+height, pos[2])
                uv = (x*.98 + .173*seed, -pos[2]/3.4 + (seed*.271)%1)
                row.append((pt, _top_normal(z, x), uv))
            if old is not None:
                _face(m, mat, (old[0], row[0], row[1], old[1]))
            old = row

    def field(rows, hand, inner, outer, height=0.):
        def clamp(z, x):
            return min(outer(z), max(inner(z), x))
        first = .067
        lay(rows, hand, lambda z: clamp(z, 0.), lambda z: clamp(z, first), p["margin"], 3, height)
        for i in range(14):
            x = first + i*.0785
            lay(rows, hand, lambda z: clamp(z, x), lambda z: clamp(z, x+.0057), p["boot"], 0, height)
            lay(rows, hand, lambda z: clamp(z, x+.0057), lambda z: clamp(z, x+.0785),
                p[boards[i%len(boards)]], i+int(hand > 0)*8, height)

    for lo, hi, well in spans:
        rows = _opening_rows(well) if well else _section_rows(lo, hi, max(3, round((hi-lo)/.115)))
        def inner(z):
            return _opening(well, z) if well else 0.
        for hand in (-1, 1):
            field(rows, hand, inner, _waterway)
            lay(rows, hand, lambda z: max(inner(z), _waterway(z)),
                lambda z: max(inner(z), min(_section(z)[0], _waterway(z)+.006)), p["boot"], 0)
            lay(rows, hand, lambda z: max(inner(z), min(_section(z)[0], _waterway(z)+.006)),
                lambda z: _section(z)[0], p["margin"], 2+hand)

    # Two lift-out leaves over the V-drive. A lower black tray is visible in the joint.
    rows = _opening_rows(c)
    for hand in (-1, 1):
        limit = lambda z: _opening(c, z)
        lay(rows, hand, lambda z: 0., limit, p["black"], 0, -.021)
        inset = (c[0]+.011, c[1]-.011, c[2]-.011, c[3]-.011, c[4]-.011)
        rows_lid = _opening_rows(inset)
        field(rows_lid, hand, lambda z: .006, lambda z: _opening(inset, z)-.042, .004)
        lay(rows_lid, hand, lambda z: _opening(inset, z)-.042,
            lambda z: _opening(inset, z), p["margin"], 1+hand, .004)


def _box_collider(x, z, width, length, lower, upper):
    return ((x, (lower+upper)/2, z), (width, upper-lower, length), 0.)


_probe = _top(-1.83, .25)
DECK_PROBE = _probe
DETAIL_VIEW = ((-.15, 1.215, .27), (.30, .65, -.99))
COLLIDERS = [
    _box_collider(0, -3.30, .22, .45, .15, .95),
    _box_collider(0, -2.96, .55, .38, -.04, .935),
    _box_collider(0, -2.59, .93, .38, -.11, .898),
    _box_collider(0, -2.00, 1.37, .82, -.14, _probe[1]),
    _box_collider(0, -1.31, 1.66, .56, -.20, .787),
    _box_collider(0, -.20, 1.67, 1.63, -.26, .059),
    _box_collider(0, .775, 2.10, .33, -.22, .719),
    _box_collider(0, 1.495, 1.68, 1.14, -.25, .059),
    _box_collider(0, 2.48, 1.98, .83, -.19, .701),
    _box_collider(0, 3.17, 1.72, .57, -.17, .717),
    _box_collider(0, 3.745, 1.35, .29, .115, .171),
    _box_collider(0, 1.77, 1.57, .51, .06, .355),
]
for _hand in (-1, 1):
    COLLIDERS.extend((
        _box_collider(_hand*1.014, -.215, .164, 1.60, -.16, .666),
        _box_collider(_hand*1.037, 1.486, .196, 1.12, -.15, .660),
        _box_collider(_hand*.455, .164, .646, .51, .06, .366),
    ))


def _oriented(m, mat, points, outward):
    points = [p for i,p in enumerate(points) if dist(p,points[i-1]) > 1e-8]
    if len(points)<3:
        return
    a, b, c = points[:3]
    if _dot(cross(subtract(b, a), subtract(c, a)), outward) < 0:
        points = list(reversed(points))
    m._face(mat, points)


def _axes(axis):
    n = normalized(axis)
    reference = (0, 1, 0) if abs(n[1]) < .93 else (0, 0, 1)
    u = normalized(cross(reference, n))
    return u, cross(n, u), n


def _local(origin, u, v, n, x, y, z):
    return tuple(origin[i]+x*u[i]+y*v[i]+z*n[i] for i in range(3))


def _lathe(m, mat, origin, axis, profile, segments=32):
    """Turn a polished stepped part about any spindle. Axial stations run aft/out."""
    u, v, n = _axes(axis)
    radial = [tuple(u[i]*cos(t)+v[i]*sin(t) for i in range(3)) for t in _lin(0, tau, segments)[:-1]]
    rings = [[_offset(_offset(origin, n, h), ray, radius) for ray in radial]
             for h, radius in profile]
    for k, ((a, ra), (b, rb)) in enumerate(zip(profile, profile[1:])):
        normals = [normalized(tuple((b-a)*r-(rb-ra)*t for r, t in zip(ray, n))) for ray in radial]
        for i in range(segments):
            j = (i+1)%segments
            _face(m, mat, ((rings[k][i], normals[i], None), (rings[k][j], normals[j], None),
                           (rings[k+1][j], normals[j], None), (rings[k+1][i], normals[i], None)))
    for k, sign in ((0, -1), (-1, 1)):
        if profile[k][1] == 0:
            continue
        outward = tuple(t*sign for t in n)
        center = _offset(origin, n, profile[k][0])
        for i, point in enumerate(rings[k]):
            _oriented(m, mat, [center, point, rings[k][(i+1)%segments]], outward)


def _well_outline(spec):
    rows = _opening_rows(spec)
    right = [(_opening(spec, z), z) for z in rows]
    aft = [(x, rows[-1]) for x in _lin(right[-1][0], -right[-1][0], 10)[1:-1]]
    bow = [(x, rows[0]) for x in _lin(-right[0][0], right[0][0], 10)[1:-1]]
    return right + aft + [(-x, z) for x, z in reversed(right)] + bow


def _well(m, p, spec):
    outline = _well_outline(spec)
    mid = (spec[0]+spec[1])*.5
    tops = [_top(z, x) for x, z in outline]
    def ring(scale, y):
        return [(x*scale, y(height), mid+(z-mid)*scale) for x, height, z in tops]

    levels = (tops, ring(.994, lambda y: y-.028), ring(.974, lambda y: y-.059),
              ring(.963, lambda y: y-.116), ring(.953, lambda y: y-.127),
              ring(.937, lambda y: .200), ring(.915, lambda y: .046))
    for k, key in enumerate(("margin", "margin", "leather", "chrome", "liner", "margin")):
        a, b = levels[k:k+2]
        for i in range(len(a)):
            j = (i+1) % len(a)
            inward = (-a[i][0], .22, mid-a[i][2])
            _oriented(m, p[key], [a[i], a[j], b[j], b[i]], inward)
    tube(m, p["margin"], ring(.993, lambda y: y-.003), .016, 8, True)

    for i, point in enumerate(levels[-1]):
        nxt = levels[-1][(i+1)%len(outline)]
        _oriented(m, p["black"], [(0, .046, mid), point, nxt], (0, 1, 0))
    # Removable longitudinal teak sole boards stand over the black caulking.
    for board in range(-12, 12):
        a, b = board*.080+.0021, (board+1)*.080-.0021
        def board_point(z, f):
            width = _opening(spec, z)*.915
            u = min(width, max(-width, a+(b-a)*f))
            physical_z = _top(z, _opening(spec, z))[2]
            return u, .059, mid+(physical_z-mid)*.915
        _grid(m, p["teak"], _opening_rows(spec, 5), (0, 1), board_point,
              lambda z, f: (0, 1, 0), lambda pt: (pt[0]*1.3+.1*board, -pt[2]/2.3))

    # The coaming grab handles leave room to wrap four fingers underneath.
    for hand in (-1, 1):
        z = mid+.004
        x = hand*(_opening(spec, z)*.956-.004)
        ends = [(x, .469, z+d) for d in (-.194, .194)]
        for end in ends:
            _lathe(m, p["chrome"], end, (-hand, 0, 0), ((0, .030), (.013, .028)), 16)
        bar = [(x, .47, z-.194), (x-hand*.043, .476, z-.184), (x-hand*.065, .479, z-.151),
               (x-hand*.065, .479, z+.151), (x-hand*.043, .476, z+.184), (x, .47, z+.194)]
        tube(m, p["chrome"], bar, .013, 10)
        # A long open map pocket and its bound lip sit below the handle.
        pocket_width = .457 if spec == FRONT_WELL else .34
        z0, z1 = z-pocket_width/2, z+pocket_width/2
        def pocket_point(zp, h):
            w = _opening(spec, zp)*.939
            pull = .010+.046*h
            return (hand*(w-pull), .258+.095*h, zp)
        _grid(m, p["insert"], _lin(z0, z1, 6), (0, .75, 1), pocket_point,
              lambda zp, h: (-hand, 0, 0))
        lip = [pocket_point(q, 1) for q in _lin(z0, z1, 7)]
        tube(m, p["piping"], lip, .006, 7)
        for zp in (z0, z1):
            a, b = pocket_point(zp, 0), pocket_point(zp, 1)
            _oriented(m, p["piping"], [a, b, (b[0]+hand*.054, b[1], zp)],
                      (0, 0, -1 if zp == z0 else 1))


def _seat_pad(m, p, center, width, length, back, channels):
    """Sewn cushion with a fluted inset, a piped perimeter and a shaped backside."""
    uaxis = (1, 0, 0)
    vaxis = normalized((0, 1, .185)) if back else normalized((0, -.065, 1))
    naxis = normalized((0, .185, -1)) if back else normalized((0, 1, .065))
    seam_positions = [-.67 + 1.34*i/channels for i in range(1, channels)]
    fade = lambda a, b, x: max(0., min(1., (x-a)/(b-a)))

    def xy(u, v):
        return (u*width*.5*(1-.116*abs(v)**5), v*length*.5*(1-.14*abs(u)**5))

    def face(u, v):
        x, y = xy(u, v)
        puff = max(0., 1-u**4)*max(0., 1-v**4)
        depth = .035+.053*puff+.028*abs(u)**3*(1-v**4)
        groove = max((max(0., 1-(abs(u-s)/.041)**2)**2 for s in seam_positions), default=0.)
        depth -= .012*groove*fade(.72, .57, abs(v))
        return _local(center, uaxis, vaxis, naxis, x, y, depth)

    us = sorted(set([-.86, -.67, 0., .67, .86, -1., 1.]
                    + [s+dx for s in seam_positions for dx in (-.042, 0., .042)]))
    vs = (-1., -.89, -.72, -.57, -.31, 0., .31, .57, .72, .89, 1.)
    previous = None
    for i, u in enumerate(us):
        row = [(face(u, v), _normal(face, u, v, 1), None) for v in vs]
        if _dot(row[len(row)//2][1], naxis) < 0:
            row = [(pt, tuple(-k for k in n), uv) for pt, n, uv in row]
        if previous is not None:
            for j in range(len(vs)-1):
                inner = abs((us[i-1]+u)*.5) < .67 and abs((vs[j]+vs[j+1])*.5) < .72
                _face(m, p["insert" if inner else "leather"], (previous[j], row[j], row[j+1], previous[j+1]))
        previous = row

    edge = ([(u, -1.) for u in us] + [(1., v) for v in vs[1:]]
            + [(u, 1.) for u in reversed(us[:-1])] + [(-1., v) for v in reversed(vs[1:-1])])
    shell = [face(u, v) for u, v in edge]
    outer = []
    for u, v in edge:
        x, y = xy(u, v)
        outer.append(normalized(tuple(u*uaxis[i]+v*vaxis[i] for i in range(3))))
    for scale, h, key in ((1.021, .014, "leather"), (1.019, -.027, "leather"),
                          (.992, -.052, "leather"), (.950, -.065, "margin" if back else "piping")):
        ring = []
        for u, v in edge:
            x, y = xy(u, v)
            ring.append(_local(center, uaxis, vaxis, naxis, x*scale, y*scale, h))
        for i in range(len(ring)):
            j = (i+1)%len(ring)
            _oriented(m, p[key], [shell[i], shell[j], ring[j], ring[i]], outer[i])
        shell = ring
    base = _offset(center, naxis, -.074)
    for i, point in enumerate(shell):
        _oriented(m, p["margin" if back else "piping"], [point, shell[(i+1)%len(shell)], base],
                  tuple(-a for a in naxis))

    rim = _lin(-1, 1, 7)
    perimeter = ([(u, -1.) for u in rim] + [(1., v) for v in rim[1:]]
                 + [(u, 1.) for u in reversed(rim[:-1])] + [(-1., v) for v in reversed(rim[1:-1])])
    welt = []
    for u, v in perimeter:
        x, y = xy(u, v)
        welt.append(_local(center, uaxis, vaxis, naxis, 1.021*x, 1.021*y, .015))
    tube(m, p["piping"], welt, .0045, 7, True)
    # On a real seat this cord captures the two hides in the same seam.
    u0, v0 = .67, .72
    insert = ([face(u, -v0) for u in _lin(-u0, u0, 8)] +
              [face(u0, v) for v in _lin(-v0, v0, 7)[1:]] +
              [face(u, v0) for u in _lin(u0, -u0, 8)[1:]] +
              [face(-u0, v) for v in _lin(v0, -v0, 7)[1:-1]])
    tube(m, p["boot"], insert, .0036, 6, True)


def _seating(m, p):
    for hand in (-1, 1):
        x = hand*.45
        for y, w, h, d, key in ((.135, .486, .155, .392, "margin"), (.210, .603, .045, .458, "chrome")):
            rounded_box(m, p[key], (x, y, .161), (w, h, d), .021)
        _seat_pad(m, p, (x, .280, .134), .750, .577, False, 6)
        _seat_pad(m, p, (x, .581, .443), .751, .505, True, 6)
        for inner in (-1, 1):
            tube(m, p["chrome"], [(x+inner*.326, .240, .192), (x+inner*.326, .271, .380),
                                  (x+inner*.326, .443, .459)], .016, 9)

    rounded_box(m, p["margin"], (0, .164, 1.776), (1.528, .226, .414), .056)
    _seat_pad(m, p, (0, .264, 1.742), 1.604, .501, False, 11)
    _seat_pad(m, p, (0, .541, 1.909), 1.592, .448, True, 11)


def _plaque(m, mat, center, axis, width, height, thickness):
    axes = _axes(axis)
    old = None
    count = 28 if max(width, height) > .3 else 20
    for z, scale in ((0, .96), (.25*thickness, 1.), (.76*thickness, 1.), (thickness, .96)):
        ring = []
        for t in _lin(0, tau, count)[:-1]:
            u, v = cos(t), sin(t)
            x = .5*width*scale*abs(u)**.68*(1 if u >= 0 else -1)
            y = .5*height*scale*abs(v)**.68*(1 if v >= 0 else -1)
            ring.append(_local(center, *axes, x, y, z))
        if old is not None:
            for i, point in enumerate(ring):
                j = (i+1) % len(ring)
                outward = subtract(point, _offset(center, axes[2], z))
                _oriented(m, mat, [old[i], old[j], ring[j], point], outward)
        old = ring
    c = _offset(center, axes[2], thickness)
    for i, point in enumerate(old):
        _oriented(m, mat, [c, point, old[(i+1)%len(old)]], axes[2])


# Single-line instrument engraving, including the home port and fuel marking.
_GLYPHS = {
    "0": (((.22, 0), (.76, 0), (1, .2), (1, .80), (.76, 1), (.22, 1), (0, .80), (0, .20), (.22, 0)),),
    "1": (((.15, .76), (.55, 1), (.55, 0)), ((.13, 0), (.94, 0))),
    "2": (((0, .77), (.23, 1), (.78, 1), (1, .77), (.91, .61), (0, 0), (1, 0)),),
    "3": (((0, .88), (.27, 1), (.78, 1), (1, .76), (.72, .53), (.42, .53)),
          ((.72, .53), (1, .29), (.81, .02), (.25, 0), (0, .13))),
    "4": (((.76, 0), (.76, 1), (0, .32), (1, .32)),),
    "5": (((1, 1), (.12, 1), (.06, .53), (.71, .58), (1, .42), (.94, .13), (.70, 0), (0, .07)),),
    "6": (((.89, .95), (.55, 1), (.17, .75), (0, .35), (.14, .06), (.68, 0),
           (1, .18), (.97, .44), (.66, .53), (.06, .42)),),
    "8": (((.22, .52), (.0, .75), (.17, .96), (.77, 1), (1, .78), (.76, .52),
           (.19, .5), (0, .24), (.20, .02), (.78, 0), (1, .25), (.76, .52)),),
    "A": (((0, 0), (.5, 1), (1, 0)), ((.24, .38), (.78, .38))),
    "B": (((0, 0), (0, 1), (.65, 1), (.92, .85), (.86, .65), (.58, .54), (0, .54)),
          ((.58, .54), (.93, .41), (1, .21), (.79, .04), (.55, 0), (0, 0))),
    "E": (((1, 1), (0, 1), (0, 0), (1, 0)), ((0, .53), (.8, .53))),
    "F": (((1, 1), (0, 1), (0, 0)), ((0, .53), (.8, .53))),
    "I": (((.18, 1), (.87, 1)), ((.52, 1), (.52, 0)), ((.12, 0), (.89, 0))),
    "K": (((0, 0), (0, 1)), ((.95, 1), (0, .43), (1, 0))),
    "L": (((0, 1), (0, 0), (1, 0)),),
    "M": (((0, 0), (0, 1), (.5, .47), (1, 1), (1, 0)),),
    "P": (((0, 0), (0, 1), (.68, 1), (.98, .83), (.98, .65), (.69, .50), (0, .50)),),
    "R": (((0, 0), (0, 1), (.65, 1), (.94, .85), (.94, .66), (.68, .51), (0, .51)),
          ((.56, .51), (1, 0))),
    "S": (((1, .85), (.72, 1), (.27, .98), (0, .78), (.14, .59),
           (.79, .43), (1, .24), (.80, .04), (.27, 0), (0, .13)),),
    "T": (((0, 1), (1, 1)), ((.5, 1), (.5, 0))),
    "U": (((0, 1), (0, .22), (.22, 0), (.76, 0), (1, .22), (1, 1)),),
    "Y": (((0, 1), (.5, .54), (1, 1)), ((.5, .54), (.5, 0))),
}


def _stroke(m, mat, xy, transform, weight):
    for (x0, y0), (x1, y1) in zip(xy, xy[1:]):
        d = dist((x0, y0), (x1, y1))
        if d < 1e-8:
            continue
        x, y = (y1-y0)*weight/(2*d), (x0-x1)*weight/(2*d)
        pts = [transform(x0+x, y0+y), transform(x1+x, y1+y),
               transform(x1-x, y1-y), transform(x0-x, y0-y)]
        m._face(mat, pts)


def _legend(m, mat, text, x, y, height, transform, weight, tracking=.21, italic=0.):
    w, advance = height*.65, height*(.65+tracking)
    start = x - ((len(text)-1)*advance+w)*.5
    for i, letter in enumerate(text):
        for stroke in _GLYPHS.get(letter, ()):
            path = [(start+i*advance+w*a+height*italic*b, y+height*b) for a, b in stroke]
            _stroke(m, mat, path, transform, weight)


def _gauge(m, p, at, axis, r, label, numbers, pointer):
    u, v, n = _axes(axis)
    _lathe(m, p["chrome"], at, n, ((0, r*.94), (.004, r), (.015, r), (.022, r*.932)), 38)
    _lathe(m, p["black"], at, n, ((.022, r*.895), (.0235, r*.88)), 38)
    _lathe(m, p["gauge"], at, n, ((.0235, r*.869), (.0242, r*.865)), 38)
    flat = lambda x, y: _local(at, u, v, n, x, y, .0251)
    ticks = len(numbers)*3-2
    for i in range(ticks):
        theta = (215-250*i/(ticks-1))*pi/180
        c, s = cos(theta), sin(theta)
        major = i%3 == 0
        a = r*(.679 if major else .757)
        key = "signal" if i >= ticks-3 and label == "RPM" else "boot"
        _stroke(m, p[key], [(a*c, a*s), (.837*r*c, .837*r*s)], flat, r*(.026 if major else .014))
        if major:
            _legend(m, p["boot"], numbers[i//3], r*.535*c, r*.539*s-r*.07, r*.152,
                    flat, r*.021, tracking=.10)
    _legend(m, p["boot"], label, 0, -.505*r, r*.135, flat, .016*r, tracking=.20)
    c, s = cos(pointer), sin(pointer)
    needle = [(-.160*r*c+.053*r*s, -.160*r*s-.053*r*c), (.76*r*c, .76*r*s),
              (-.160*r*c-.053*r*s, -.160*r*s+.053*r*c)]
    _oriented(m, p["signal"], [_local(at, u, v, n, x, y, .0272) for x, y in needle], n)
    _lathe(m, p["gold"], at, n, ((.027, r*.075), (.030, r*.055)), 16)


def _dash_z(x, y):
    return -.853-.277*(y-.62)+.037*x*x


def _dashboard(m, p):
    def top(x):
        return .746-.026*x*x+.031*max(0., 1-((x-.412)/.395)**4)
    def low(x):
        return .416+.031*abs(x/.89)**2
    xs = _lin(-.855, .855, 31)
    for a, b in zip(xs, xs[1:]):
        ta, tb, la, lb = top(a), top(b), low(a), low(b)
        at, bt = (a, ta, _dash_z(a, ta)), (b, tb, _dash_z(b, tb))
        ab, bb = (a, la, _dash_z(a, la)), (b, lb, _dash_z(b, lb))
        _oriented(m, p["mahogany"], [at, bt, bb, ab], (0, .2, 1))
        _oriented(m, p["margin"], [at, (a, _top(-1.026, a)[1]-.010, -1.032),
                                   (b, _top(-1.026, b)[1]-.010, -1.032), bt], (0, 1, 0))
        _oriented(m, p["liner"], [ab, bb, (b, lb-.02, -1.015), (a, la-.02, -1.015)], (0, -1, 0))
    tube(m, p["margin"], [(x, top(x), _dash_z(x, top(x))) for x in xs], .022, 10)
    tube(m, p["chrome"], [(x, low(x)+.012, _dash_z(x, low(x))) for x in xs], .0058, 8)

    axis = normalized((0, .277, 1))
    def at(x, y, d=0.):
        return _offset((x, y, _dash_z(x, y)), axis, d)

    _plaque(m, p["brushed"], at(.433, .630, .004), axis, .753, .235, .009)
    _plaque(m, p["margin"], at(.433, .630, .015), axis, .729, .214, .005)
    _gauge(m, p, at(.267, .637, .024), axis, .085, "KTS", ("0", "10", "20", "30", "40", "50"), 2.71)
    _gauge(m, p, at(.480, .638, .026), axis, .091, "RPM", ("0", "1", "2", "3", "4", "5", "6"), 2.73)
    _gauge(m, p, at(.679, .635, .029), axis, .061, "FUEL", ("E", "1", "F"), .91)
    _plaque(m, p["chrome"], at(-.428, .596, .001), axis, .602, .195, .009)
    _plaque(m, p["leather"], at(-.428, .596, .011), axis, .579, .172, .005)
    _lathe(m, p["chrome"], at(-.428, .646, .020), axis, ((0, .019), (.009, .017)), 18)
    grab = [at(x, y, d) for x, y, d in ((-.638, .541, .017), (-.628, .541, .053),
                                        (-.60, .541, .063), (-.257, .541, .063),
                                        (-.228, .541, .052), (-.218, .541, .017))]
    tube(m, p["chrome"], grab, .0105, 10)
    for i, x in enumerate((-.072, .008, .091)):
        _lathe(m, p["chrome"], at(x, .49, .006), axis, ((0, .017), (.008, .017), (.012, .012)), 18)
        _lathe(m, p["black"], at(x, .49, .018), axis, ((0, .007), (.021, .010), (.027, .014)), 16)
        _lathe(m, p["boot" if i!=1 else "signal"], at(x, .49, .043), axis, ((0, .009), (.003, .008)), 12)

    wheel_n = normalized((0, .435, 1))
    wheel_base = at(.429, .531, .035)
    _lathe(m, p["black"], wheel_base, wheel_n, ((0, .060), (.045, .048), (.075, .032)), 28)
    _lathe(m, p["brushed"], wheel_base, wheel_n, ((.055, .029), (.257, .032)), 28)
    hub = _offset(wheel_base, wheel_n, .265)
    u, v, n = _axes(wheel_n)
    def wheel(r, theta, axial):
        return _local(hub, u, v, n, r*cos(theta), r*sin(theta), axial)
    circle = _lin(0, tau, 58)[:-1]
    tube(m, p["margin"], [wheel(.182, t, .018) for t in circle], .0145, 10, True)
    tube(m, p["gold"], [wheel(.183, t, .030) for t in circle], .0030, 6, True)
    for tilt in (pi/7, 6*pi/7, -pi/2):
        for d in (-.11, 0, .11):
            tube(m, p["chrome"], [wheel(.047, tilt+d*1.6, .005), wheel(.102, tilt+d, -.002),
                                  wheel(.175, tilt+d*.63, .016)], .0048, 8)
        tube(m, p["brushed"], [wheel(.155, tilt-.084, .013), wheel(.155, tilt+.084, .013)], .006, 8)
    _lathe(m, p["chrome"], hub, n, ((-.019, .040), (0, .056), (.017, .054), (.023, .047)), 34)
    _lathe(m, p["boot"], hub, n, ((.023, .043), (.032, .039), (.035, .031)), 30)
    _lathe(m, p["gel"], hub, n, ((.035, .018), (.038, .016)), 24)

    # The throttle and shift lever pivot inside the starboard coaming.
    control = (.852, .472, -.410)
    _plaque(m, p["chrome"], control, (-1, 0, 0), .231, .167, .018)
    _lathe(m, p["black"], (.832, .467, -.410), (-1, 0, 0), ((0, .049), (.017, .045)), 22)
    for origin, knob, key in (((.805, .473, -.422), (.770, .687, -.514), "margin"),
                               ((.820, .471, -.327), (.792, .606, -.290), "boot")):
        tube(m, p["chrome"], [origin, (knob[0], knob[1]-.053, knob[2]+.012), knob], .009, 10)
        ellipsoid(m, p[key], knob, (.020, .032, .021), 16, 8)

    for hand in (-1, 1):
        x = hand*.431
        foot = [(x-.224, .104, -.553), (x+.224, .104, -.553),
                (x+.224, .189, -.728), (x-.224, .189, -.728)]
        _oriented(m, p["margin"], foot, (0, 1, .45))
        for d in (.024, .077, .131):
            y = .104+d*(.085/.175)
            tube(m, p["brushed"], [(x-.194, y+.006, -.553-d), (x+.194, y+.006, -.553-d)], .0055, 8)


def _glass(t, h, hand):
    base_x = 1.019*sin(1.545*t)
    z = -1.245+.146*t+.255*t**3+.304*t**7
    floor = _top(z, base_x)[1]+.017
    height = .372+.064*sin(pi*t)-.205*t**3
    return (hand*base_x*(1-.037*h), floor+height*h,
            z+(.143+.066*t)*h+.016*sin(pi*h))


def _windscreen(m, p):
    ts = _lin(0, 1, 18)
    for hand in (-1, 1):
        screen = lambda t, h: _glass(t, h, hand)
        _grid(m, p["glass"], ts, (0., .33, .67, 1.), screen, lambda t, h: _normal(screen, t, h, hand))
        for h in (0., 1.):
            edge = [screen(t, h) for t in ts]
            tube(m, p["black"], edge, .014 if h else .021, 8)
            tube(m, p["chrome"], [_offset(pt, (0, 1 if h else -1, 0), .006) for pt in edge],
                 .012 if h else .017, 10)
        tip = [screen(1, h) for h in _lin(0, 1, 5)]
        tube(m, p["chrome"], tip, .015, 10)
        for t in (.63, .99):
            x, y, z = screen(t, 0)
            _plaque(m, p["chrome"], (x, y-.018, z), (0, 1, 0), .087, .122, .012)
            foot = (x+hand*.012, y+.006, z+.068)
            tube(m, p["brushed"], [foot, screen(t, .35 if t < .9 else .67)], .009, 9)

    center = [_glass(0, h, 1) for h in _lin(0, 1, 7)]
    tube(m, p["black"], center, .018, 10)
    tube(m, p["chrome"], [_offset(pt, (0, 0, -1), .007) for pt in center], .0145, 10)
    tube(m, p["brushed"], [_offset(pt, (0, 0, 1), .009) for pt in center], .010, 9)
    # One wiper on the helmsman's pane, with a separate blade and sprung arm.
    def outside(t, h, gap):
        return _offset(_glass(t, h, 1), _normal(lambda a,b: _glass(a,b,1),t,h,-1), gap)
    pivot = outside(.235, .085, .011)
    _lathe(m, p["chrome"], pivot, (.08, .22, -1), ((0, .026), (.017, .024), (.022, .017)), 20)
    arm = [outside(t, h, .023) for t,h in ((.235,.085), (.247,.21), (.385,.422), (.424,.456))]
    tube(m, p["brushed"], arm, .006, 8)
    blade = [outside(t, .456+(t-.424)*.66, .008) for t in _lin(.296, .568, 10)]
    tube(m, p["black"], blade, .0078, 8)


def _cleat(m, p, x, z, length):
    x, y, z = _top(z, x)
    for k in (-1, 1):
        foot_z = z+k*length*.17
        _plaque(m, p["brushed"], (x, y, foot_z), (0, 1, 0), .069, .081, .010)
        _lathe(m, p["chrome"], (x, y+.010, foot_z), (0, 1, 0),
               ((0., .027), (.014, .022), (.049, .016), (.061, .020)), 16)
    # The narrowing horns turn upward at both ends. The space between their
    # two pedestals accepts an eye splice.
    def horn(t, angle):
        a = abs(t)
        r = .017*(1-.59*a**2)
        return x+r*cos(angle), y+.065+.023*a**2+r*.80*sin(angle), z+.5*length*t
    def norm(t, angle):
        return _normal(horn, t, angle, -1)
    _grid(m, p["chrome"], _lin(-1, 1, 10), _lin(0, tau, 10), horn, norm)
    for t in (-1, 1):
        pts = [horn(t, a) for a in _lin(0, tau, 10)[:-1]]
        for i in range(1,len(pts)-1):
            _oriented(m, p["chrome"], [pts[0],pts[i],pts[i+1]], (0,0,t))


def _air_scoop(m, p, x, station, facing):
    """A chrome ram and matching extractor let the engine compartment breathe."""
    x,y,z = _top(station, x)
    _plaque(m,p["black"],(x,y+.001,z),(0,1,0),.161,.243,.012)
    _plaque(m,p["chrome"],(x,y+.012,z),(0,1,0),.157,.237,.008)
    def section(t, angle):
        # The mouth looks into a recessed throat. Its roof runs down into a teardrop tail.
        width = .072*(1-.905*t**2)
        height = .047*(1-.87*t**1.5)
        return x+width*cos(angle), y+.022+height*(1+sin(angle)), z+facing*(.091-.209*t)
    def outside(t, a):
        # The fractional power at the first ring has a one-sided derivative.
        ta, tb = max(0, t-.0003), min(1, t+.0003)
        n = normalized(cross(subtract(section(tb, a),section(ta, a)),
                             subtract(section(t,a+.0003),section(t,a-.0003))))
        return tuple(v*facing for v in n)
    arc = _lin(0, tau, 20)
    _grid(m,p["chrome"],_lin(0,1,7),arc,section,outside)
    lip=[section(0,a) for a in arc[:-1]]
    tube(m,p["brushed"],lip,.006,7,True)
    deep = [(x+(pt[0]-x)*.84, y+.065+(pt[1]-y-.065)*.78, pt[2]-.033*facing) for pt in lip]
    for i, point in enumerate(lip):
        j=(i+1)%len(lip)
        _oriented(m,p["black"],[point,lip[j],deep[j],deep[i]],(x-point[0],y+.066-point[1],facing*.035))
    center=(x,y+.065,deep[0][2])
    for i, point in enumerate(deep):
        _oriented(m,p["gauge"],[center,point,deep[(i+1)%len(deep)]],(0,0,facing))
    for k in (-1,0,1):
        dz = z+.070*facing
        tube(m,p["brushed"],[(x+k*.031,y+.039,dz),(x+k*.031,y+.094,dz)],.0037,7)


def _deck_hardware(m, p):
    for hand in (-1, 1):
        _cleat(m,p,hand*.385,-2.61,.277)
        _cleat(m,p,hand*.865,3.015,.250)
        _air_scoop(m,p,hand*.922,2.369,-1)
        _air_scoop(m,p,hand*.897,2.723,1)
        for station in (2.456, 3.023):
            x,y,z=_top(station,hand*_opening(ENGINE_BAY,station))
            for dx in (-.023,.023):
                rounded_box(m,p["brushed"],(x+dx,y+.007,z),(.038,.011,.078),.004)
                for off in (-.024,.024):
                    m.cyl(p["chrome"],(x+dx,y+.014,z+off),.005,.003,10)
            for a,b in ((-.041,-.015),(-.012,.012),(.015,.041)):
                tube(m,p["chrome"],[(x,y+.015,z+a),(x,y+.015,z+b)],.008,10)
        x,y,z=_top(2.573,hand*.148)
        _plaque(m,p["chrome"],(x,y+.003,z),(0,1,0),.054,.098,.007)
        tube(m,p["brushed"],[(x,y+.009,z-.029),(x,y+.022,z-.025),
                             (x,y+.024,z+.023),(x,y+.009,z+.029)],.0055,8)

    x,y,z=_top(2.962,-.842)
    _lathe(m,p["chrome"],(x,y+.003,z),(0,1,0),((0,.047),(.005,.051),(.009,.049)),32)
    _lathe(m,p["brushed"],(x,y+.011,z),(0,1,0),((0,.040),(.006,.039)),28)
    flat = lambda a,b:(x-a,y+.0183,z+b)
    _legend(m,p["gauge"],"FUEL",0,.001,.012,flat,.0017)
    _stroke(m,p["black"],[(-.013,-.012),(.013,-.012)],flat,.0034)

    # Combination running light with physically separate port and starboard lenses.
    x,y,z=_top(-3.115,0)
    ellipsoid(m,p["chrome"],(0,y+.016,z),(.098,.029,.142),24,9)
    ellipsoid(m,p["black"],(0,y+.053,z-.022),(.090,.039,.096),24,9)
    for hand,key in ((-1,"red"),(1,"green")):
        ellipsoid(m,p[key],(hand*.067,y+.057,z-.034),(.033,.032,.069),20,9)
    ellipsoid(m,p["chrome"],(0,y+.086,z-.019),(.092,.017,.103),24,9)
    tube(m,p["chrome"],[(0,y+.021,z-.133),(0,y+.078,z-.119),(0,y+.092,z-.082)],.006,9)


def _transom_mark(x,y):
    v=(y+.084)/.734
    for _ in range(4):
        edge=_side(TRANSOM,v,1)
        f=x/edge[0]
        v=(y+.084-_section(TRANSOM)[2]*v**4*(1-f*f))/.734
    result=_transom(x/_side(TRANSOM,v,1)[0],v)
    return result[0],result[1],result[2]+.0035


def _quarter_flash(m,p):
    for hand in (-1,1):
        for offset,span in ((0,1.82),(-.053,1.14)):
            def spear(t,v):
                z=3.075-span+span*t
                y=.721+.072*t-.041*sin(t*pi)+offset + .024*max(0.,sin(pi*t))**.45*v
                return _offset(_side(z,y,hand),(hand,0,0),.0025)
            _grid(m,p["boot" if offset==0 else "gold"],_lin(0,1,26),(-1,1),spear,
                  lambda t,v:(hand,0,0))
    _legend(m,p["gold"],"BRISA 24",0,.426,.091,_transom_mark,.0063,tracking=.29,italic=.15)
    _legend(m,p["boot"],"LUMA BAY",0,.356,.033,_transom_mark,.0028,tracking=.31)


def _swim_step(m, p):
    def deck(u, v):
        half = .758+.038*sin(pi*v)-.073*v*v
        return u*half, .174-.005*u*u, 3.541+.336*v-.084*u*u
    us = _lin(-1, 1, 16)
    for i in range(4):
        v0, v1 = i*.25+.016, (i+1)*.25-.016
        top = [[deck(u, v) for u in us] for v in (v0, v1)]
        bottom = [[_offset(pt, (0,-1,0), .032) for pt in row] for row in top]
        for j in range(len(us)-1):
            for ring, toward in ((top, (0,1,0)), (bottom, (0,-1,0))):
                points = [ring[0][j],ring[0][j+1],ring[1][j+1],ring[1][j]]
                _face(m,p["teak"],[(q,toward,(q[2]*1.6+i*.09,-q[0]/2.3)) for q in points])
            for k, s in ((0,-1),(1,1)):
                _oriented(m,p["margin"],[top[k][j],top[k][j+1],bottom[k][j+1],bottom[k][j]],(0,0,s))
        for k, s in ((0,-1),(-1,1)):
            _oriented(m,p["margin"],[top[0][k],bottom[0][k],bottom[1][k],top[1][k]],(s,0,0))
    tube(m,p["chrome"],[_offset(deck(u,.986),(0,-1,0),.014) for u in us],.012,10)
    for x in (-.545,.545):
        bearing=_transom_mark(x,.071)
        _plaque(m,p["brushed"],bearing,(0,-.13,1),.093,.138,.015)
        tube(m,p["brushed"],[(x,.106,bearing[2]),(x,.144,3.583),(x,.142,3.806)],.018,10)
        tube(m,p["chrome"],[(x,.015,bearing[2]),(x,.025,bearing[2]+.051),(x,.142,3.773)],.014,10)

    # A two-rung boarding ladder goes below the waterline on the starboard side.
    for x in (.359,.668):
        end = _transom_mark(x,.204)
        _plaque(m,p["chrome"],end,(0,0,1),.073,.089,.009)
        tube(m,p["chrome"],[(x,.218,end[2]),(x,.257,3.594),(x,.263,3.724),(x,.248,3.820),
                            (x,.215,3.881),(x,.156,3.909),(x,-.305,3.909)],.0155,12)
        ellipsoid(m,p["black"],(x,-.307,3.909),(.016,.017,.016),12,6)
    for y in (.019,-.211):
        rounded_box(m,p["teak"],(.514,y,3.918),(.317,.026,.067),.009)
        for d in (-.017,.017):
            tube(m,p["piping"],[(.384,y+.013,3.918+d),(.646,y+.013,3.918+d)],.0037,7)


def _stern_outlets(m,p):
    axis=normalized((0,-.143,1))
    u,v,n=_axes(axis)
    for x in (-.633,.633):
        center=_transom_mark(x,.252)
        profile=((0,.076),(.011,.081),(.046,.076),(.051,.069),(.047,.056),(.005,.054))
        old=None
        for depth,r in profile:
            ring=[_local(center,u,v,n,r*cos(a),r*sin(a),depth) for a in _lin(0,tau,28)[:-1]]
            if old is not None:
                da,dr=depth-old_depth,r-old_r
                normals=[normalized(tuple(da*(u[k]*cos(t)+v[k]*sin(t))-dr*n[k] for k in range(3)))
                         for t in _lin(0,tau,28)[:-1]]
                for i,point in enumerate(ring):
                    j=(i+1)%len(ring)
                    _face(m,p["black" if depth==.005 else "chrome"],
                          ((old[i],normals[i],None),(old[j],normals[j],None),
                           (ring[j],normals[j],None),(point,normals[i],None)))
            old,old_depth,old_r=ring,depth,r
        c=_offset(center,n,.005)
        for i,pt in enumerate(old):
            _oriented(m,p["black"],[c,pt,old[(i+1)%len(old)]],n)
    z=_transom_mark(0,.248)[2]
    for x in (-.05,.05):
        _lathe(m,p["chrome"],(x,.248,z),(0,0,1),((0,.020),(.008,.018)),18)
    tube(m,p["chrome"],[(-.05,.248,z),(-.05,.248,z+.039),(-.035,.248,z+.058),
                         (.035,.248,z+.058),(.05,.248,z+.039),(.05,.248,z)],.0085,10)


def _burgee(m,p):
    x,y,z=_top(3.35,-.487)
    axis=normalized((0,.98,.18))
    _lathe(m,p["chrome"],(x,y,z),axis,((0,.037),(.010,.037),(.020,.021),(.051,.017)),24)
    _lathe(m,p["margin"],(x,y,z),axis,((.036,.013),(.501,.008)),18)
    peak=_offset((x,y,z),axis,.502)
    ellipsoid(m,p["gold"],peak,(.015,.020,.015),14,7)
    def flag(t,v):
        return (peak[0]+.233*t+.032*t*sin(t*7.7+v*.54*(1-t)),
                peak[1]-.035-.172*(1-t)*v-.046*t+.012*sin(t*7+v*.6*(1-t))*t,
                peak[2]+.161*t+.014*t*sin(t*7+v*.54*(1-t))-.030*(1-t)*v)
    for lo,hi,key in ((0,.418,"signal"),(.418,.54,"boot"),(.54,.638,"gel"),(.638,1,"signal")):
        for side in (-1,1):
            def fabric(t,v):
                pt=flag(t,v)
                return pt[0]+side*.0006,pt[1],pt[2]-side*.0007
            _grid(m,p[key],_lin(0,1,14),[lo,hi],fabric,lambda t,v:_normal(flag,min(t,.997),v,side))
    tube(m,p["boot"],[flag(0,v) for v in _lin(0,1,4)],.004,7)
    for v in (.04,.96):
        fx,fy,fz=flag(0,v)
        tube(m,p["gold"],[(fx,fy,fz+.004),(fx-.012,fy,fz),(fx,fy,fz-.007)],.0034,6)


def _running_gear(m,p):
    prop=(0,-.531,2.509)
    n=normalized((0,-.127,1))
    u,v,_=_axes(n)
    _lathe(m,p["brushed"],prop,n,((-1.15,.020),(.066,.020)),24)
    _lathe(m,p["bronze"],prop,n,((-.105,.028),(-.049,.045),(.032,.050),(.086,.033),(.107,.013)),32)
    for x in (-.126,.126):
        tube(m,p["bronze"],[(x,-.280,1.988),(x*.67,-.377,2.035),(0,-.479,2.109)],.021,10)
    _lathe(m,p["bronze"],_offset(prop,n,-.398),n,((-.061,.036),(.061,.036)),24)

    for blade in range(3):
        def leaf(s,k,side):
            flare=max(0.,sin(pi*s))**.63 if 0 < s < 1 else 0.
            theta=blade*tau/3 + .24+.48*s+.13*s*s+(.133*(1-s)+.442*flare)*k
            radius=.035+.198*s
            axial=.033*(1-s)+.067*k*flare*(.41+.59*s)+.018*(1-k*k)*flare
            axial+=side*(.0032*(1-s)+.0012+.0018*(1-k*k)*flare)
            return _local(prop,u,v,n,radius*cos(theta),radius*sin(theta),axial)
        radial,chord=_lin(0,1,11),_lin(-1,1,8)
        for side in (-1,1):
            def shell(s,k):
                return leaf(s,k,side)
            def normal(s,k):
                s=min(s,.978)
                a,b=max(0.,s-.0004),min(1.,s+.0004)
                norm=normalized(cross(subtract(shell(b,k),shell(a,k)),
                                      subtract(shell(min(s,.99998),k+.0004),shell(min(s,.99998),k-.0004))))
                if norm is None:
                    return tuple(i*side for i in n)
                return norm if _dot(norm,n)*side>0 else tuple(-i for i in norm)
            _grid(m,p["bronze"],radial,chord,shell,normal)
        for k in (-1,1):
            for a,b in zip(radial,radial[1:]):
                points=[leaf(a,k,-1),leaf(b,k,-1),leaf(b,k,1),leaf(a,k,1)]
                _oriented(m,p["bronze"],points,subtract(leaf(a,k,1),leaf(a,0,1)))

    _lathe(m,p["bronze"],(0,-.294,2.968),(0,1,0),((-.104,.022),(.068,.022)),24)
    _lathe(m,p["bronze"],(0,-.274,2.968),(0,1,0),((-.018,.060),(.017,.059)),24)
    def rudder(r,s,side):
        fore=2.905+.062*r
        chord=.283-.060*r+.041*sin(pi*r)
        thickness=.022*max(0.,sin(pi*s))**.68*(1-.40*s)*(1-.32*r)
        return thickness*side,-.327-.357*r+.034*r**4*(2*s-1)**2,fore+chord*s
    for side in (-1,1):
        def normal(r,s):
            a,b=max(0.,s-.0003),min(1.,s+.0003)
            result=normalized(cross(subtract(rudder(r+.0003,s,side),rudder(r-.0003,s,side)),
                                    subtract(rudder(r,b,side),rudder(r,a,side))))
            return result if result[0]*side>0 else tuple(-i for i in result)
        _grid(m,p["bronze"],_lin(0,1,7),_lin(0,1,12),lambda r,s:rudder(r,s,side),normal)
    for r,sign in ((0,1),(1,-1)):
        for a,b in zip(_lin(0,1,12),_lin(0,1,12)[1:]):
            _oriented(m,p["bronze"],[rudder(r,a,-1),rudder(r,b,-1),rudder(r,b,1),rudder(r,a,1)],(0,sign,0))


def build(m):
    p=_materials(m)
    _hull(m,p)
    _deck(m,p)
    _well(m,p,FRONT_WELL)
    _well(m,p,AFT_WELL)
    _seating(m,p)
    _dashboard(m,p)
    _windscreen(m,p)
    _deck_hardware(m,p)
    _quarter_flash(m,p)
    _swim_step(m,p)
    _stern_outlets(m,p)
    _burgee(m,p)
    _running_gear(m,p)
