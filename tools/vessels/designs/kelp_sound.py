"""Kelp Sound 32, a welded island sportfisher from Luma Bay.

The lines plan is taken at the sheer. Sections lean aft as they descend at
the stem. The cockpit sole and the wheelhouse share a continuous level.
"""
from functools import lru_cache
from math import atan2, cos, degrees, dist, pi, sin, tau

from architecture.geometry import Model, polygon
from vehicles.geometry import Profile, add, clamp, cross, divisions, dot, lerp, mul, samples, sub, unit
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Kelp Sound 32"
CATEGORY = "Катера"
STEM, TRANSOM = -4.94, 4.65
SOLE = .467
DOOR_Z = .66

# Station, sheer breadth/2, chine breadth/2, keel, chine and sheer heights.
LINES = Profile([
    (STEM,  .014, .011, -.050, .082, 1.487),
    (-4.65, .272, .092, -.205, .031, 1.428),
    (-4.17, .670, .310, -.380, -.013, 1.345),
    (-3.54, 1.081, .648, -.540, -.073, 1.264),
    (-2.77, 1.361, .995, -.644, -.143, 1.190),
    (-1.88, 1.531, 1.267, -.694, -.212, 1.118),
    (-.78,  1.628, 1.484, -.710, -.242, 1.052),
    ( .66,  1.665, 1.573, -.681, -.231, 1.009),
    (1.90,  1.662, 1.588, -.617, -.185,  .990),
    (3.25,  1.619, 1.553, -.536, -.125,  .985),
    (4.11,  1.552, 1.490, -.476, -.081,  .999),
    (TRANSOM, 1.466, 1.408, -.441, -.052, 1.017),
])
_lines = lru_cache(maxsize=8192)(LINES)
STATIONS = divisions(LINES.z, .16)
GATE_LEFT, GATE_RIGHT = .23, .86       # Fractions of the transom half-breadth.


def _materials(m):
    finishes = {
        "hull": ("Bull kelp marine enamel", "#527f70", .43, .16),
        "plate": ("Kelp protective doubling plates", "#426e61", .49, .24),
        "bottom": ("Smoke green antifouling", "#414e4b", .76, .035),
        "stripe": ("Waterline and coaming ivory", "#d4d7ba", .46, .10),
        "milk": ("Milk enamel wheelhouse", "#e7e5d2", .39, .10),
        "liner": ("Warm interior appliance enamel", "#d4d1ba", .53, .06),
        "deck": ("Rolled aluminium deck margins", "#9aa9a0", .57, .36),
        "grit": ("Silica nonslip deck compound", "#a9b5a8", .86, .015, 0, 1, "plaster"),
        "green": ("Deep green cockpit mouldings", "#3f6157", .49, .10),
        "steel": ("Ground and passivated stainless", "#b2beb6", .30, .76),
        "alloy": ("Welded salt washed aluminium", "#84978f", .47, .69),
        "dark": ("Vulcanised dark gunwale rubber", "#303b39", .75, .015),
        "frame": ("Graphite powdercoat", "#35484a", .38, .32),
        "glass": ("Pale island pilothouse glass", "#9ebfc3", .125, .13, 0, .30),
        "brass": ("Marine bronze and shaft fittings", "#ae8f59", .40, .65),
        "wood": ("Oiled sapele plywood", "#926346", .48, .015, 0, 1, "wood"),
        "vinyl": ("Tobacco saddle marine vinyl", "#ac7653", .61, .012),
        "welt": ("Warm saddle piping", "#d1a37a", .54),
        "canvas": ("Sage fender textile", "#8d9d8e", .78),
        "orange": ("Vermilion safety equipment", "#de6942", .48, .025),
        "rope": ("Golden braided pot warp", "#caab72", .84),
        "display": ("Sounder display", "#193a43", .25, .02, .10),
        "chart": ("Navigation chart water", "#8ab5b4", .37, .015, .18),
        "land": ("Chart islands and dial ink", "#e3d39e", .55, 0, .12),
        "signal": ("Turquoise instrument phosphor", "#77d1c3", .34, 0, .46),
        "red": ("Port red sector lens", "#dc4644", .21, .075, .77),
        "navgreen": ("Starboard green sector lens", "#48bb78", .21, .075, .66),
        "lamp": ("Opal work lamp glass", "#ffdfad", .26, .03, .59),
    }
    return {key: m.mat(*description) for key, description in finishes.items()}


def _point(a, b, t):
    return tuple(lerp(x, y, t) for x, y in zip(a, b))


def _face(m, mat, points, outward, normals=None, uvs=None):
    keep = []
    for i, p in enumerate(points):
        if not keep or dist(p, points[keep[-1]]) > 1e-8:
            keep.append(i)
    if len(keep) > 2 and dist(points[keep[0]], points[keep[-1]]) < 1e-8:
        keep.pop()
    if len(keep) < 3:
        return
    a, b, c = (points[i] for i in keep[:3])
    if dot(cross(sub(b, a), sub(c, a)), outward) < 0:
        keep.reverse()
    m._face(mat, [points[i] for i in keep],
            normals=[normals[i] for i in keep] if normals is not None else None,
            uvs=[uvs[i] for i in keep] if uvs is not None else None)


def _ring_rect(x0, x1, y0, y1, rx, ry=None, steps=4):
    """A rounded outline in its own two-dimensional plane."""
    ry = rx if ry is None else ry
    rx, ry = min(rx, (x1-x0)/2), min(ry, (y1-y0)/2)
    result = []
    for x, y, angle in ((x1-rx, y1-ry, 0), (x0+rx, y1-ry, pi/2),
                        (x0+rx, y0+ry, pi), (x1-rx, y0+ry, 3*pi/2)):
        for i in range(steps+1):
            t = angle + pi*i/(2*steps)
            result.append((x + rx*cos(t), y + ry*sin(t)))
    return result


def _basis(axis):
    axis = unit(axis)
    ref = (0, 1, 0) if abs(axis[1]) < .90 else (0, 0, 1)
    u = unit(cross(ref, axis))
    return u, cross(axis, u)


def _turned(m, mat, origin, direction, profile, n=24):
    """Revolve an axial tool profile. Keep the nose rounds soft and flanges sharp."""
    axis = unit(direction)
    u, v = _basis(axis)
    radial = [add(mul(u, cos(tau*j/n)), mul(v, sin(tau*j/n))) for j in range(n)]
    rings = [[add(add(origin, mul(axis, z)), mul(r, radius)) for r in radial]
             for z, radius in profile]
    slopes = []
    for (a, r), (b, s) in zip(profile, profile[1:]):
        length = dist((a, r), (b, s))
        slopes.append(((b-a)/length, (r-s)/length))
    for i, (low, high) in enumerate(zip(rings, rings[1:])):
        ends = []
        for neighbor in (i-1, i+1):
            q, t = slopes[i]
            if 0 <= neighbor < len(slopes):
                q2, t2 = slopes[neighbor]
                if q*q2+t*t2 > .76:
                    c = dist((0, 0), (q+q2, t+t2))
                    q, t = (q+q2)/c, (t+t2)/c
            ends.append([add(mul(r, q), mul(axis, t)) for r in radial])
        for j in range(n):
            k = (j+1) % n
            ns = (ends[0][j], ends[0][k], ends[1][k], ends[1][j])
            outward = add(mul(radial[j], slopes[i][0]), mul(axis, slopes[i][1]))
            _face(m, mat, (low[j], low[k], high[k], high[j]), outward, ns)


def _hoop(m, mat, center, axis, radius, gauge, n=32, sides=8):
    u, v = _basis(axis)
    points = [add(center, add(mul(u, radius*cos(tau*j/n)), mul(v, radius*sin(tau*j/n))))
              for j in range(n)]
    tube(m, mat, points, gauge, sides, closed=True)


def _side_prism(m, mat, x0, x1, yz):
    outline, cap = polygon(yz)
    lo = [(x0, y, z) for y, z in outline]
    hi = [(x1, y, z) for y, z in outline]
    for a, b, c in cap:
        m.tri(mat, lo[c], lo[b], lo[a])
        m.tri(mat, hi[a], hi[b], hi[c])
    for i in range(len(lo)):
        m.quad(mat, lo[i-1], lo[i], hi[i], hi[i-1])


def _rake(z):
    t = clamp((z-STEM)/(TRANSOM-STEM))
    return .745*(1-t)**5 - .132*t**6


def _side(z, v, hand):
    w, c, _, yc, sheer = _lines(z)
    fore = 1-clamp((z-STEM)/5.7)
    hollow = (w-c)*(.18-fore*.56)*v*(1-v)
    return hand*(lerp(c, w, v)+hollow), lerp(yc, sheer, v), z+_rake(z)*(1-v)


def _bottom(z, f, hand):
    _, c, keel, chine, _ = _lines(z)
    fore = 1-clamp((z-STEM)/(TRANSOM-STEM))
    return (hand*c*f, keel+(chine-keel)*f*(1+.11*(1-f)),
            z+_rake(z)+.21*fore**5*(1-f*f))


def _side_height(z, y, hand):
    _, _, _, chine, sheer = _lines(z)
    return _side(z, (y-chine)/(sheer-chine), hand)


_BOTTOM_FRACTIONS = samples(0,1,.14)


def _midship():
    stem = [_bottom(STEM, f, 1) for f in _BOTTOM_FRACTIONS]
    for a,b in zip(stem,stem[1:]):
        if a[1] <= 0 <= b[1]:
            forward = lerp(a[2],b[2],-a[1]/(b[1]-a[1]))
            return (forward+_side_height(TRANSOM,0,1)[2])/2
    raise ValueError("The stem must intersect the design waterline")


_MIDSHIP = _midship()


def _at_waterline(point):
    x,y,z = point
    return x,y,z-_MIDSHIP


class _StationModel(Model):
    """Keep offsets on the lines plan while delivering geometry about midships."""

    def __init__(self, target):
        self.target = target
        self.materials = target.materials
        self.lettering = target.lettering

    def _face(self, mat, points, uvs=None, normals=None):
        self.target._face(mat, [_at_waterline(p) for p in points], uvs, normals)


DECK_PROBE = _at_waterline((.69, SOLE, 2.33))
DETAIL_VIEW = (_at_waterline((-.13, SOLE+1.65, .27)), _at_waterline((.31, 1.39, -1.87)))


def _shell_strip(m, mat, fn, ts, hand, bottom=False):
    rows = []
    for z in STATIONS:
        row = []
        for t in ts:
            p = fn(z, t)
            along = sub(fn(min(TRANSOM, z+.0003), t), fn(max(STEM, z-.0003), t))
            across = sub(fn(z, t+.0002), fn(z, t-.0002))
            n = unit(cross(across, along))
            if dot(n, (hand, -.8 if bottom else 0, 0)) < 0:
                n = mul(n, -1)
            row.append((p, n))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for j in range(len(ts)-1):
            pts, ns = zip(a[j], b[j], b[j+1], a[j+1])
            _face(m, mat, pts, ns[0], ns)


def _stripe_course(m, mat, z_values, section, hand):
    last = None
    for z in z_values:
        row = section(z)
        if last:
            for j in range(len(row)-1):
                # The profile is ordered from its lower to its upper edge.
                forward = sub(row[j], last[j])
                across = sub(row[j+1], row[j])
                n = mul(cross(across, forward), hand)
                _face(m, mat, (last[j], row[j], row[j+1], last[j+1]), n)
        last = row


def _rub(z, hand, offset, drop):
    y = _lines(z)[4] - drop
    x, y, zz = _side_height(z, y, hand)
    return x+hand*offset, y, zz


def _shell(m, p):
    for hand in (-1, 1):
        _shell_strip(m, p["bottom"], lambda z, f: _bottom(z, f, hand),
                     _BOTTOM_FRACTIONS, hand, bottom=True)
        def part(z, t, lo, hi):
            _, _, _, yc, ys = _lines(z)
            boot = max(yc+.012, .038)
            levels = (yc, boot, boot+.032, ys)
            return _side_height(z, lerp(levels[lo], levels[hi], t), hand)
        for material, a, b, steps in (("bottom", 0, 1, 2), ("stripe", 1, 2, 1), ("hull", 2, 3, 8)):
            _shell_strip(m, p[material], lambda z, t: part(z, t, a, b),
                         samples(0, 1, 1/steps), hand)
        for material, profile in (
            ("alloy", ((.000, .151), (.028, .150), (.033, .144),
                       (.033, .058), (.029, .052), (.000, .051))),
            ("dark", ((.029, .140), (.047, .137), (.067, .122),
                      (.070, .096), (.061, .080), (.043, .065), (.029, .064))),
        ):
            _stripe_course(m, p[material], STATIONS,
                           lambda z: [_rub(z, hand, off, h) for off, h in profile], hand)

        # A sacrificial rubbing plate and its TIG seams follow the actual shell.
        plate_stations = divisions([-2.20, -1.92, -.52, 1.14, 2.81, 4.15, 4.38], .24)
        def armor(z):
            taper = min(clamp((z+2.20)/.30), clamp((4.38-z)/.25))
            middle = .515 + .075*(1-clamp((z+2.2)/3.2))**2
            points = []
            for depth, delta in ((.002,-.071),(.013,-.064),(.013,.062),(.002,.070)):
                x, y, zz = _side_height(z, middle + delta*(.12+.88*taper), hand)
                points.append((x+depth*hand, y, zz))
            return points
        _stripe_course(m, p["plate"], plate_stations, armor, hand)
        for z in (-1.92, -.52, 1.14, 2.81, 4.15):
            lo, hi = armor(z)[1:3]
            tube(m, p["alloy"], [lo, hi], .0045, 6)
        for j in (0, 3):
            tube(m, p["plate"], [armor(z)[j] for z in plate_stations], .004, 6)
        # The lower chine turns the spray outward. Its width dies into the stem.
        def chine_rail(z):
            grow = clamp((z-STEM-.25)/1.4)
            x, y, zz = _bottom(z, 1, hand)
            return [(x+hand*d*grow, y+h*grow, zz)
                    for d, h in ((-.008, -.014), (.053, -.012), (.054,.004), (.0,.053))]
        _stripe_course(m, p["bottom"], STATIONS[3:], chine_rail, hand)

    for hand in (-1, 1):
        ys = samples(0, 1, .125)
        for a, b in zip(ys, ys[1:]):
            _face(m, p["bottom"], (_bottom(TRANSOM, a, hand), _bottom(TRANSOM, b, hand),
                                  (hand*_lines(TRANSOM)[1]*b, _lines(TRANSOM)[3], TRANSOM+_rake(TRANSOM)),
                                  (hand*_lines(TRANSOM)[1]*a, _lines(TRANSOM)[3], TRANSOM+_rake(TRANSOM))),
                  (0, 0, 1))
    for a,b in zip(_BOTTOM_FRACTIONS,_BOTTOM_FRACTIONS[1:]):
        _face(m,p["bottom"],(_bottom(STEM,a,-1),_bottom(STEM,b,-1),_bottom(STEM,b,1),
                             _bottom(STEM,a,1)),(0,0,-1))
    for a, b in zip(samples(0, 1, .20), samples(0, 1, .20)[1:]):
        _face(m, p["hull"], (_side(STEM, a, -1), _side(STEM, b, -1),
                             _side(STEM, b, 1), _side(STEM, a, 1)), (0, 0, -1))


def _deck_y(z, x):
    w, _, _, _, y = _lines(z)
    return y+.039*max(0., 1-(x/w)**2)


def _cap_width(z):
    return .163 + .143*(1-clamp((z-.60)/.60))


def _cabin_half(z):
    for left,right in zip(_HOUSE,_HOUSE[1:]):
        if z <= right[2]:
            return lerp(left[0],right[0],clamp((z-left[2])/(right[2]-left[2])))
    return _HOUSE[-1][0]


def _transom(m, p):
    _, _, _, chine, sheer = _lines(TRANSOM)
    def pos(f, y, inner=False):
        x, yy, z = _side_height(TRANSOM, y, 1)
        return f*x, yy, z-(.101 if inner else 0)
    widths = (-1., -.86, -.68, -.47, 0, GATE_LEFT, GATE_RIGHT, .90, .982, 1.)
    heights = (chine, .038, .070, SOLE-.026, SOLE+.027, SOLE+.075, sheer-.151, sheer-.052, sheer)
    for i, (a, b) in enumerate(zip(heights, heights[1:])):
        for u, v in zip(widths, widths[1:]):
            if u == GATE_LEFT and a >= SOLE+.027:
                continue
            if u in (-.86,.90) and a >= SOLE-.026 and b <= SOLE+.075:
                for f,normal in ((u,(1,0,0)),(v,(-1,0,0))):
                    _face(m,p["alloy"],(pos(f,a),pos(f,b),pos(f,b,True),pos(f,a,True)),normal)
                for y,normal in ((a,(0,1,0)),(b,(0,-1,0))):
                    if y in (SOLE-.026,SOLE+.075):
                        _face(m,p["alloy"],(pos(u,y),pos(v,y),pos(v,y,True),pos(u,y,True)),normal)
                continue
            mat = ("bottom", "stripe", "hull", "hull", "hull", "hull", "dark", "hull")[i]
            for inside, material in ((False, mat), (True, "liner")):
                if inside and b < SOLE:
                    continue
                _face(m, p[material], (pos(u,a,inside), pos(v,a,inside),
                                      pos(v,b,inside), pos(u,b,inside)),
                      (0, 0, -1 if inside else 1))
            if b == sheer or (u == GATE_LEFT and b == SOLE+.027):
                _face(m, p["deck"], (pos(u,b), pos(v,b), pos(v,b,True), pos(u,b,True)), (0,1,0))
        if a >= SOLE+.027:
            for fraction, direction in ((GATE_LEFT, 1), (GATE_RIGHT, -1)):
                _face(m, p["alloy"], (pos(fraction,a), pos(fraction,b),
                                     pos(fraction,b,True), pos(fraction,a,True)), (direction,0,0))
    # Sliding fish door stowed inside the starboard quarter; the threshold stays open.
    gate_x = pos(GATE_RIGHT, .78, True)[0]-.025
    rounded_box(m, p["plate"], (gate_x,.763,4.060), (.072,.487,.845), .024)
    tube(m, p["dark"], [(gate_x,.997,3.653), (gate_x,.997,4.465)], .026, 10)
    for z in (3.72, 4.40):
        m.box(p["alloy"], (gate_x-.043,.70,z), (.020,.236,.047))
    tube(m, p["steel"], [(gate_x-.040,.823,3.70), (gate_x-.085,.822,3.70),
                         (gate_x-.085,.728,3.70), (gate_x-.040,.727,3.70)], .011, 8)
    # Backing lugs keep the nameboard parallel to the transom lettering.
    for x in (-1.03, .08):
        m.box(p["plate"], (x,.752,4.620), (.105,.13,.054))
    rounded_box(m, p["green"], (-.47,.760,4.646), (1.39,.318,.040), .019)
    m.sign("KELP SOUND", (-.47,.795,4.668), 1.13,.185, color="#eae5c9")
    m.sign("LUMA BAY", (-.47,.676,4.669), .51,.074, color="#d3ceb4")


def _slab(m, mat, outline, y0, y1, tile=None):
    """Machined flat deck insert, with a UV scale independent of its dimensions."""
    rim, cap = polygon(outline)
    top = [(x,y1,z) for x,z in rim]
    for a,b,c in cap:
        points = (top[c],top[b],top[a])
        m._face(mat, points, uvs=[(x/tile,z/tile) for x,_,z in points] if tile else None)
    for i, q in enumerate(top):
        last = top[i-1]
        m.quad(mat, last, q, (q[0],y0,q[2]), (last[0],y0,last[2]))


def _deck(m, p):
    fore_break = -2.63
    stations = divisions([*LINES.z, fore_break, -2.624, -2.40, -2.247, DOOR_Z, .96, 1.23], .18)
    def sole_end(z):
        return z-.174*clamp((z-4.39)/(TRANSOM-4.39))
    for a, b in zip(stations, stations[1:]):
        wa, wb = _lines(a)[0], _lines(b)[0]
        foreship = b <= fore_break+.00001
        for hand in (-1, 1):
            if foreship:
                for f0, f1 in zip((0,.30,.68,.94), (.30,.68,.94,1.)):
                    points = [(hand*w*f,_deck_y(z,w*f),z)
                              for z,w,f in ((a,wa,f0),(b,wb,f0),(b,wb,f1),(a,wa,f1))]
                    material = "grit" if f1 <= .94 else "deck"
                    _face(m, p[material], points, (0,1,0),
                          uvs=[(x/.65,z/.65) for x,_,z in points] if material=="grit" else None)
                continue
            def rail(z, w):
                # The short turn-out at the coach-house corner is continuous.
                cockpit_w = w-_cap_width(z)
                if z <= DOOR_Z:
                    iw = min(_cabin_half(z)-.015, w-.12)
                else:
                    iw = lerp(_cabin_half(DOOR_Z)-.015, cockpit_w, clamp((z-DOOR_Z)/.55))
                return [(hand*w,_deck_y(z,w),z), (hand*(w-.036),_deck_y(z,w-.036)+.004,z),
                        (hand*iw,_deck_y(z,iw)+.004,z), (hand*(iw-.009),_deck_y(z,iw)-.031,z),
                        (hand*(iw+.034),SOLE-.027,sole_end(z))]
            left, right = rail(a,wa), rail(b,wb)
            for j, (mat,n) in enumerate((("deck",(0,1,0)),("deck",(0,1,0)),
                                          ("alloy",(-hand,0,0)),("liner",(-hand,0,0)))):
                _face(m,p[mat],(left[j],right[j],right[j+1],left[j+1]),n)
            _face(m,p["deck"],((0,SOLE-.015,sole_end(a)),left[-1],right[-1],
                               (0,SOLE-.015,sole_end(b))),(0,1,0))
    for hand in (-1,1):
        w = _lines(fore_break)[0]
        _face(m, p["liner"], ((0,SOLE-.016,fore_break),(hand*(w-.292),SOLE-.016,fore_break),
                             (hand*(w-.017),_deck_y(fore_break,w),fore_break),
                             (0,_deck_y(fore_break,0),fore_break)),
              (0,0,1))
    cabin_sole=[(-.818,-2.62),(.818,-2.62),(1.102,-2.37),(1.211,-2.195),
                (1.215,.703),(1.190,.730),(-1.190,.730),(-1.215,.703),
                (-1.211,-2.195),(-1.102,-2.37)]
    _slab(m,p["grit"],cabin_sole,SOLE-.026,SOLE,.46)
    # Independently removable sole plates leave gutters clear to the after scuppers.
    rows = ((.75,1.74,1.453),(1.755,3.055,1.440),(3.073,3.86,1.385),(3.878,4.476,1.307))
    for a,b,width in rows:
        for lo,hi in ((-width,-.522),(-.505,.505),(.522,width)):
            _slab(m,p["grit"],_ring_rect(lo,hi,a,b,.023),SOLE-.015,SOLE,.46)
    for z in (1.89,2.93):
        for x in (-.413,.413):
            m.cyl(p["steel"], (x,SOLE+.003,z), .031,.006,16)
            tube(m, p["dark"], [(x-.016,SOLE+.007,z),(x+.016,SOLE+.007,z)], .003, 6)
    for h in (-1,1):
        for z,width in ((2.42,1.480),(3.55,1.425),(4.25,1.324)):
            m.box(p["frame"], (h*width,SOLE-.004,z), (.055,.009,.199))
            for dz in (-.077,-.047,-.017,.013,.043,.073):
                m.box(p["alloy"], (h*width,SOLE+.002,z+dz), (.055,.008,.009))
    _transom(m,p)


def _roof_under(x, z):
    return 2.562+.071*(1-(x/1.49)**2)-.009*(z+1)


def _window(m, p, a, b, d, c, outward):
    """Round-corner aperture, pressed reveal, glazing seal and inner trim ring.

    a,b are the sill. c,d are directly above a,b. The returned coordinates
    also place the wiper bearings and sliding-sash handles on their panels.
    """
    n = unit(cross(sub(b,a), sub(c,a)))
    if dot(n,outward)<0:
        n = mul(n,-1)
    width, height = (dist(a,b)+dist(c,d))*.5, (dist(a,c)+dist(b,d))*.5
    def point(u,v,depth=0.):
        return add(_point(_point(a,b,u),_point(c,d,u),v),mul(n,depth))
    def rim(inset, radius, depth):
        return [point(u,v,depth) for u,v in _ring_rect(inset/width,1-inset/width,
                inset/height,1-inset/height,radius/width,radius/height,steps=4)]
    def surround(one,two,mat,front):
        for i in range(len(one)):
            _face(m,p[mat],(one[i-1],one[i],two[i],two[i-1]),front)
    skin = rim(0,0,0)
    trim = rim(.042,.083,0)
    flange = rim(.045,.080,.012)
    lip = rim(.064,.061,.012)
    gasket = rim(.074,.051,.003)
    opening = rim(.081,.045,-.012)
    inner_seal = rim(.075,.051,-.032)
    inner_trim = rim(.059,.069,-.044)
    inside = rim(0,0,-.044)
    surround(skin,trim,"milk",n)
    surround(trim,flange,"alloy",n)
    surround(flange,lip,"steel",n)
    surround(lip,gasket,"dark",n)
    surround(gasket,opening,"dark",n)
    surround(opening,inner_seal,"dark",mul(n,-1))
    surround(inner_seal,inner_trim,"alloy",mul(n,-1))
    surround(inner_trim,inside,"liner",mul(n,-1))
    center = point(.5,.5,-.012)
    for i in range(len(opening)):
        _face(m,p["glass"],(center,opening[i-1],opening[i]),n)
    return point


_HOUSE = (
    # Sill x,y,z and corresponding upper corner x,z, starboard half.
    (0,1.607,-2.746, 0,-2.965),
    (.907,1.607,-2.624, .875,-2.841),
    (1.225,1.602,-2.247, 1.180,-2.455),
    (1.255,1.524,-.922, 1.208,-1.053),
    (1.289,1.488,DOOR_Z, 1.237,DOOR_Z),
)


def _windshield_wiper(m,p,point):
    pivot, lower = point(.65,.934,.024), point(.43,.30,.028)
    _turned(m,p["frame"],pivot,(0,0,-1),((-.005,.022),(.018,.022),(.029,.013)),12)
    m.beam(p["frame"],pivot,lower,.018,.012)
    m.beam(p["alloy"],point(.665,.92,.032),point(.486,.37,.036),.009,.008)
    m.beam(p["dark"],point(.193,.212,.031),point(.684,.399,.031),.018,.016)
    m.beam(p["frame"],point(.30,.253,.039),point(.584,.360,.039),.020,.009)


def _house_side(m,p,hand):
    for i,(one,two) in enumerate(zip(_HOUSE,_HOUSE[1:])):
        def jamb(data):
            x,y,z,xt,zt = data
            return (hand*x,y,z), (hand*xt,_roof_under(xt,zt)+.006,zt)
        a,c = jamb(one)
        b,d = jamb(two)
        outward = ((0,0,-1),(hand,0,-.85),(hand,0,0),(hand,0,0))[i]
        point = _window(m,p,a,b,d,c,outward)
        low_a,low_b = (a[0],SOLE-.022,a[2]),(b[0],SOLE-.022,b[2])
        _face(m,p["milk"],(low_a,low_b,b,a),outward)
        def inboard(q):
            x,y,z = q
            return x*.960,y,-1.05+(z+1.05)*.970
        inside = [inboard(q) for q in (low_a,low_b,b,a)]
        _face(m,p["liner"],inside,mul(outward,-1))
        _face(m,p["wood"],(a,b,inside[2],inside[3]),(0,1,0))
        if i==0:
            _windshield_wiper(m,p,point)
        if i==3:
            for u,mat,r in ((.508,"alloy",.015),(.520,"dark",.009)):
                tube(m,p[mat],[point(u,.075,.006),point(u,.927,.006)],r,9)
            tube(m,p["frame"],[point(.546,.406,-.024),point(.561,.411,-.045),
                              point(.561,.536,-.045),point(.546,.540,-.024)],.009,8)
            # A teak handrail mounted to the window sill clear of the stanchions.
            ends = [point(u,-.151,.053) for u in (.15,.84)]
            for f,end in zip((.15,.84),ends):
                tube(m,p["steel"],[point(f,-.17,.0),end],.019,10)
            tube(m,p["wood"],ends,.025,12)
        if i in (0,2):
            tube(m,p["steel"],[point(.08,-.028,.002),point(.92,-.028,.002)],.007,8)


def _aft_wall(m,p):
    for lo,hi,sill in ((-1.285,-.32,1.49),(.673,1.285,1.780)):
        rounded_box(m,p["milk"],((lo+hi)/2,(sill+SOLE)*.5,DOOR_Z),
                    (hi-lo,sill-SOLE,.070),.015)
        roof_l,roof_r = _roof_under(lo,DOOR_Z),_roof_under(hi,DOOR_Z)
        _window(m,p,(lo,sill,DOOR_Z+.036),(hi,sill,DOOR_Z+.036),
                (hi*.962,roof_r+.005,DOOR_Z+.036),(lo*.962,roof_l+.005,DOOR_Z+.036),(0,0,1))
    m.box(p["milk"],(.176,2.490,DOOR_Z),(.988,.193,.072))
    for x in (-.320,.674):
        m.box(p["steel"],(x,1.434,DOOR_Z+.008),(.025,1.933,.085))
    m.box(p["alloy"],(.178,SOLE+.012,DOOR_Z+.024),(.990,.026,.117))
    # The leaf parks in front of the fixed port light and leaves 95 cm clear.
    lo,hi,z = -1.244,-.273,DOOR_Z+.105
    rounded_box(m,p["green"],((lo+hi)/2,.931,z),(hi-lo,.868,.055),.020)
    _window(m,p,(lo,1.365,z+.028),(hi,1.365,z+.028),
            (hi,2.392,z+.028),(lo,2.392,z+.028),(0,0,1))
    for x in (lo+.019,hi-.019):
        m.box(p["alloy"],(x,.938,z+.026),(.022,.842,.014))
    for y in (.502,2.410):
        rounded_box(m,p["alloy"],(-.293,y,z-.005),(1.945,.042,.080),.014)
    for x in (-1.10,-.418):
        m.box(p["frame"],(x,2.394,z),(.062,.065,.037))
    tube(m,p["steel"],[(hi-.063,1.283,z+.032),(hi-.063,1.268,z+.078),
                       (hi-.063,1.087,z+.078),(hi-.063,1.075,z+.032)],.014,10)
    m.box(p["frame"],(hi-.061,1.001,z+.036),(.056,.067,.017))
    tube(m,p["alloy"],[(.733,1.20,DOOR_Z+.038),(.733,1.20,DOOR_Z+.093),
                       (.733,.93,DOOR_Z+.093),(.733,.93,DOOR_Z+.038)],.015,10)


_ROOF_PLAN = (
    (0,-3.204),(1.044,-3.080),(1.406,-2.607),(1.439,.901),
    (1.359,1.204),(-1.359,1.204),(-1.439,.901),(-1.406,-2.607),(-1.044,-3.080),
)


def _roof(m,p):
    outline = []
    for i,here in enumerate(_ROOF_PLAN):
        a,b = _ROOF_PLAN[i-1],_ROOF_PLAN[(i+1)%len(_ROOF_PLAN)]
        before = _point(here,a,.104/dist(here,a))
        after = _point(here,b,.104/dist(here,b))
        for k in range(5):
            t = k/4
            outline.append(_point(_point(before,here,t),_point(here,after,t),t))
    def loop(scale,lift):
        ring = []
        for x,z in outline:
            xx,zz=x*scale,-.8+(z+.8)*scale
            ring.append((xx,_roof_under(xx,zz)+lift,zz))
        return ring
    for up,material,offset in ((True,"milk",.117),(False,"liner",.0)):
        n = (0,1 if up else -1,0)
        rings = [loop(t,offset) for t in (0,.25,.5,.75,.989)]
        for left,right in zip(rings,rings[1:]):
            for i in range(len(right)):
                _face(m,p[material],(left[i-1],right[i-1],right[i],left[i]),n)
    profile = ((.989,0.),(.999,.014),(1.001,.036),(1.000,.064),
               (1.000,.094),(.996,.109),(.989,.117))
    for (a,y),(b,v),material in zip(profile,profile[1:],
                                    ("alloy","green","green","milk","milk","milk")):
        low,high=loop(a,y),loop(b,v)
        for i in range(len(high)):
            side = (high[i][2]-high[i-1][2],0,high[i-1][0]-high[i][0])
            _face(m,p[material],(low[i-1],low[i],high[i],high[i-1]),side)
    # Battens and two protected work lights on the underside of the overhang.
    for x in (-.96,.96):
        for z in (.90,-1.13):
            y=_roof_under(x,z)
            rounded_box(m,p["frame"],(x,y-.020,z),(.235,.044,.094),.015)
            rounded_box(m,p["lamp"],(x,y-.044,z),(.182,.013,.058),.006)
    for x in (-1,1):
        y = _roof_under(x,.90)-.018
        tube(m,p["alloy"],[(x,2.32,DOOR_Z+.040),(x,y,.900)],.021,12)


def _life_ring(m,p):
    center=(.983,1.488,DOOR_Z+.129)
    radius,gauge=.219,.054
    def ring_point(angle,r=radius,z=0):
        return center[0]+r*cos(angle),center[1]+r*sin(angle),center[2]+z
    for i in range(8):
        start=pi*i/4+pi/12
        end=start+pi/4
        if i%2==0:
            for a,b,mat in ((start,start+.26,"stripe"),(start+.26,end,"orange")):
                tube(m,p[mat],[ring_point(t) for t in samples(a,b,.115)],gauge,12)
        else:
            tube(m,p["orange"],[ring_point(t) for t in samples(start,end,.115)],gauge,12)
    path=[]
    for i in range(4):
        start=pi*i/2+pi/6
        for j in range(9):
            t=j/9
            path.append(ring_point(start+t*pi/2,radius+gauge+.014+.022*sin(pi*t),.002))
        q=ring_point(start,radius+gauge/2)
        tube(m,p["rope"],[ring_point(start,radius-gauge*.68,.003),
             ring_point(start,radius,.056),ring_point(start,radius+gauge+.020,.001)],.009,7)
        if i!=0:
            m.box(p["alloy"],(q[0],q[1],DOOR_Z+.071),(.064,.078,.073))
    tube(m,p["rope"],path,.007,7,closed=True)


def _house(m,p):
    for hand in (-1,1):
        _house_side(m,p,hand)
    _aft_wall(m,p)
    _roof(m,p)
    _life_ring(m,p)


_RIGHT = (1,0,0)
_DASH_UP = unit((0,.495,-.322))
_DASH_N = cross(_RIGHT,_DASH_UP)


def _plane(center,right,up):
    normal=unit(cross(right,up))
    def pos(x,y,d=0):
        return add(center,add(mul(right,x),add(mul(up,y),mul(normal,d))))
    return pos


def _panel(m,mat,pos,outline,back,front):
    n=sub(pos(0,0,1),pos(0,0))
    rim,cap=polygon(outline)
    high=[pos(x,y,front) for x,y in rim]
    low=[pos(x,y,back) for x,y in rim]
    for a,b,c in cap:
        _face(m,mat,(high[a],high[b],high[c]),n)
    for i in range(len(rim)):
        edge=sub(high[i],high[i-1])
        _face(m,mat,(low[i-1],low[i],high[i],high[i-1]),cross(edge,n))


@lru_cache(maxsize=1)
def _font():
    from PIL import ImageFont
    return ImageFont.load_default(size=96)


def _label(m,text,color,pos,cx,cy,width,height,depth):
    """Use the same embedded lettering format as Model.sign on an inclined face."""
    font=_font()
    box=font.getbbox(text)
    w,h=box[2]-box[0]+8,box[3]-box[1]+8
    h_world=min(height,width*h/w)
    w_world=h_world*w/h
    tag=m.mat("Kelp instrument "+text+" "+color,color,.58,emission=.13)
    m.lettering[tag]=(text,font,box,4)
    corners=[pos(cx+u*w_world,cy+v*h_world,depth)
             for u,v in ((-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5))]
    m._face(tag,corners,uvs=((0,1),(1,1),(1,0),(0,0)))


def _screens(m,p,x,sonar):
    center=(x,1.464,-1.643-(1.464-1.125)*.322/.495)
    xy=_plane(center,_RIGHT,_DASH_UP)
    _panel(m,p["frame"],xy,_ring_rect(-.239,.239,-.165,.165,.025),-.004,.023)
    _panel(m,p["dark"],xy,_ring_rect(-.229,.229,-.154,.154,.018),.023,.031)
    x0,x1,y0,y1=-.206,.154,-.118,.119
    _panel(m,p["display" if sonar else "chart"],xy,_ring_rect(x0,x1,y0,y1,.006),.031,.033)
    def screen(u,v,d=.035):
        return xy(lerp(x0,x1,u),lerp(y0,y1,v),d)
    for u in (.25,.5,.75):
        tube(m,p["chart" if sonar else "deck"],[screen(u,.04),screen(u,.94)],.00135,5)
    if sonar:
        floor=[(.0,.28),(.11,.29),(.22,.38),(.34,.34),(.45,.44),(.56,.48),
               (.69,.56),(.81,.48),(.91,.40),(1.,.43)]
        for (u,y),(v,h) in zip(floor,floor[1:]):
            m.quad(p["land"],screen(u,.018,.036),screen(v,.018,.036),
                   screen(v,h,.036),screen(u,y,.036))
        tube(m,p["orange"],[screen(u,y,.038) for u,y in floor],.0042,7)
        for u,v in ((.17,.60),(.44,.67),(.58,.78),(.76,.71)):
            tube(m,p["signal"],[screen(u-.036,v),screen(u,v+.031),screen(u+.033,v-.002)],.0025,6)
        _label(m,"18.6 m","#c9ede2",xy,-.109,.088,.148,.036,.039)
    else:
        islands=((.03,.66),(.06,.43),(.16,.33),(.20,.41),(.16,.52),(.18,.69),(.12,.79))
        for shore in (islands,tuple((.96-u*.71,.39+v*.63) for u,v in islands)):
            rim,cap=polygon(shore)
            for a,b,c in cap:
                _face(m,p["land"],[screen(*rim[i],.036) for i in (a,b,c)],_DASH_N)
        for off in (0.,.052,.107):
            curve=((.19+off,.02),(.26+off,.21),(.25+off,.40),(.30+off,.58),
                   (.26+off,.76),(.16+off,.96))
            tube(m,p["green"],[screen(u,v,.037) for u,v in curve],.0018,6)
        trace=((.37,.09),(.46,.29),(.50,.46),(.65,.62),(.72,.86))
        tube(m,p["orange"],[screen(u,v,.038) for u,v in trace],.0025,6)
        m.tri(p["frame"],screen(.461,.464,.039),screen(.554,.569,.039),screen(.516,.429,.039))
        _label(m,"076","#263e42",xy,.097,-.092,.075,.026,.040)
    for y in (-.086,-.035,.016):
        _panel(m,p["frame"],xy,_ring_rect(.169,.209,y-.014,y+.014,.008),.031,.038)
    _turned(m,p["alloy"],xy(.187,.085,.033),_DASH_N,
            ((0,.019),(.007,.021),(.013,.015),(.013,0)),14)


def _dial(m,p,x,y,radius,needle):
    z=-1.643-(y-1.125)*.322/.495
    center=(x,y,z)
    pos=_plane(center,_RIGHT,_DASH_UP)
    _turned(m,p["steel"],center,_DASH_N,((-.002,radius*.92),(.004,radius),
            (.012,radius),(.016,radius*.92),(.014,radius*.82)),24)
    _turned(m,p["display"],center,_DASH_N,((.012,radius*.85),(.015,radius*.83),(.015,0)),24)
    for i in range(9):
        t=-pi*.20+i*pi*1.40/8
        tube(m,p["land"],[pos(r*cos(t),r*sin(t),.016) for r in (radius*.63,radius*.78)],.0022,5)
    m.tri(p["orange"],pos(-.007,-.002,.018),pos(.007,-.003,.018),
          pos(radius*.67*cos(needle),radius*.67*sin(needle),.018))
    _turned(m,p["alloy"],pos(0,0,.017),_DASH_N,((0,.008),(.005,.007),(.005,0)),10)


def _wheel(m,p):
    axis=unit((0,.31,.951))
    root=(.526,1.246,-1.733)
    right,up=_RIGHT,unit((0,axis[2],-axis[1]))
    center=add(root,mul(axis,.257))
    xy=_plane(center,right,up)
    _turned(m,p["frame"],root,axis,((0,.076),(.033,.081),(.068,.058),(.158,.043),(.19,.035)),24)
    _turned(m,p["steel"],root,axis,((.15,.034),(.221,.034),(.236,.043),(.262,.043),(.272,.036),
                                   (.272,0)),24)
    for i in range(3):
        t=pi/6+tau*i/3
        def spoke(radius,side,depth):
            return xy(radius*cos(t)-side*sin(t),radius*sin(t)+side*cos(t),depth)
        top=[spoke(.03,-.013,.003),spoke(.062,-.023,.003),spoke(.19,-.009,.030),
             spoke(.203,.010,.030),spoke(.064,.021,.003),spoke(.03,.012,.003)]
        low=[sub(q,mul(axis,.012)) for q in top]
        for j in range(len(top)):
            _face(m,p["steel"],(low[j-1],low[j],top[j],top[j-1]),cross(sub(top[j],top[j-1]),axis))
        for j in range(1,len(top)-1):
            _face(m,p["steel"],(top[0],top[j],top[j+1]),axis)
    _hoop(m,p["steel"],xy(0,0,.027),axis,.199,.014,40,9)
    for i in range(3):
        start=tau*i/3+.30
        tube(m,p["dark"],[xy(.199*cos(t),.199*sin(t),.028)
                          for t in samples(start,start+1.50,.095)],.017,10)
    knob=xy(.199*cos(.75),.199*sin(.75),.028)
    _turned(m,p["steel"],knob,axis,((0,.020),(.045,.018),(.055,.014)),12)
    ellipsoid(m,p["dark"],add(knob,mul(axis,.062)),(.024,.024,.027),14,7)


def _helm(m,p):
    # A cantilevered console leaves room for the helmsman's knees.
    profile,cap=polygon(((1.077,-2.564),(1.077,-1.78),(1.125,-1.643),
                         (1.620,-1.965),(1.620,-2.564)))
    def cheek(hand):
        return [(hand*min(1.127,.842+.81*(z+2.624)),y,z) for y,z in profile]
    port,starboard=cheek(-1),cheek(1)
    for a,b,c in cap:
        m.tri(p["green"],port[c],port[b],port[a])
        m.tri(p["green"],starboard[a],starboard[b],starboard[c])
    for i in range(len(port)):
        m.quad(p["green"],port[i-1],port[i],starboard[i],starboard[i-1])
    for x in (-1.04,-.30,.961):
        rounded_box(m,p["liner"],(x,.777,-2.148),(.104,.617,.350),.016)
    table=[(-.879,-2.549),(.879,-2.549),(1.128,-2.244),(1.139,-2.211),
           (1.139,-1.988),(1.123,-1.956),(-1.123,-1.956),(-1.139,-1.988),
           (-1.139,-2.211),(-1.128,-2.244)]
    m.prism(p["wood"],table,1.615,1.661)
    tube(m,p["alloy"],[(-1.105,1.630,-1.958),(1.122,1.630,-1.958)],.012,10)
    _screens(m,p,.119,False)
    _screens(m,p,.636,True)
    def fascia(y):
        return -1.643-(y-1.125)*.322/.495
    cluster=_plane((-.548,1.482,fascia(1.482)),_RIGHT,_DASH_UP)
    _panel(m,p["frame"],cluster,_ring_rect(-.272,.281,-.102,.106,.022),-.004,.003)
    for x,y,r,t,caption in ((-.361,1.498,.075,.73,"RPM"),(-.556,1.498,.066,2.24,"OIL"),
                             (-.722,1.498,.065,1.95,"TEMP")):
        _dial(m,p,x,y,r,t)
        _label(m,caption,"#d2d3b9",cluster,x+.548,-.077,.068,.018,.005)
    for x,caption in ((-.742,"BILGE"),(-.647,"DECK"),(-.552,"LIVE"),(-.457,"NAV"),(-.362,"WASH")):
        y=1.318
        z=fascia(y)
        xy=_plane((x,y,z),_RIGHT,_DASH_UP)
        _panel(m,p["frame"],xy,_ring_rect(-.031,.031,-.032,.032,.006),0,.014)
        _turned(m,p["alloy"],xy(0,0,.013),_DASH_N,((0,.012),(.007,.012),(.011,.007)),12)
        tube(m,p["steel"],[xy(0,0,.019),xy(0,.014,.038)],.005,8)
        _label(m,caption,"#dedfc7",xy,0,-.047,.082,.016,.004)
    _wheel(m,p)
    # Mechanical single lever and detent marks.
    xy=_plane((.992,1.365,-1.799),_RIGHT,_DASH_UP)
    _panel(m,p["frame"],xy,_ring_rect(-.079,.079,-.112,.122,.025),-.012,.048)
    tube(m,p["dark"],[xy(.006,t,.048) for t in (-.077,0,.082)],.011,8)
    lever=(1.017,1.513,-1.640)
    tube(m,p["steel"],[xy(.004,.012,.047),(1.003,1.442,-1.698),lever],.014,12)
    ellipsoid(m,p["dark"],lever,(.039,.028,.030),16,8)
    for v in (-.075,0,.076):
        tube(m,p["stripe"],[xy(-.055,v,.049),xy(-.031,v,.049)],.003,6)
    # Direct-reading binnacle with the card, lubber mark and glass dome.
    origin=(.371,1.661,-2.303)
    _turned(m,p["frame"],origin,(0,1,0),((0,.108),(.014,.110),(.025,.092),(.052,.085),
              (.060,.099),(.072,.097),(.072,0)),28)
    for i in range(12):
        t=tau*i/12
        tube(m,p["land"],[(origin[0]+r*cos(t),1.736,origin[2]+r*sin(t)) for r in (.057,.080)],.0028,5)
    ellipsoid(m,p["glass"],(.371,1.733,-2.303),(.087,.054,.087),24,10)
    tube(m,p["orange"],[(.371,1.740,-2.217),(.371,1.760,-2.237)],.004,6)
    # Laminated paper chart, a physical lip and a reading lamp at the port station.
    chart=_plane((-.681,1.665,-2.230),_RIGHT,(0,0,-1))
    _panel(m,p["land"],chart,_ring_rect(-.34,.34,-.185,.185,.008),0,.003)
    for u in (-.20,-.05,.10,.25):
        tube(m,p["deck"],[chart(u,-.162,.004),chart(u,.164,.004)],.0015,5)
    for k in (0,.025,.052):
        curve=((-.24,-.161),(-.14,-.095),(-.178,-.013),(-.091,.056),(-.08,.14))
        tube(m,p["green"],[chart(u+k,v,.006) for u,v in curve],.0020,6)
    _turned(m,p["brass"],(-.913,1.660,-2.430),(0,1,0),
            ((0,.036),(.012,.036),(.022,.019),(.028,.014)),16)
    tube(m,p["brass"],[(-.913,1.682,-2.430),(-.913,1.833,-2.418),
                       (-.857,1.863,-2.397),(-.797,1.844,-2.372)],.011,9)
    ellipsoid(m,p["frame"],(-.788,1.838,-2.369),(.049,.021,.037),16,8)
    # Hand microphone hangs on a spring clip. The spiral actually terminates at the socket.
    socket=(-.948,1.355,-1.779)
    m.box(p["frame"],(-.975,1.44,-1.849),(.099,.144,.075))
    rounded_box(m,p["dark"],(-.968,1.399,-1.790),(.082,.124,.050),.019)
    for y in (1.411,1.424,1.437):
        m.box(p["alloy"],(-.968,y,-1.763),(.051,.004,.004))
    wire=[socket,(-.945,1.307,fascia(1.307)+.031)]
    for j in range(66):
        t=j/65
        y=1.304-.181*t
        wire.append((-.932+.015*cos(t*tau*7),y,fascia(y)+.029+.011*sin(t*tau*7)))
    wire.extend([(-.911,1.098,-1.601),(-.882,1.096,-1.608),(-.861,1.171,fascia(1.171)+.006)])
    tube(m,p["dark"],wire,.004,6)
    _turned(m,p["alloy"],wire[-1],_DASH_N,((-.006,.013),(.003,.013),(.008,.010)),12)
    # A compact VHF and speaker sit under the forward deckhead, within reach.
    rounded_box(m,p["liner"],(-.609,2.515,-2.447),(.738,.192,.212),.028)
    xy=_plane((-.610,2.508,-2.337),_RIGHT,(0,1,0))
    _panel(m,p["frame"],xy,_ring_rect(-.301,.301,-.065,.065,.016),-.010,.009)
    _panel(m,p["display"],xy,_ring_rect(-.210,-.012,-.043,.044,.010),.009,.013)
    _label(m,"CH 16","#c1e3be",xy,-.109,0,.161,.049,.015)
    _turned(m,p["dark"],xy(-.254,.002,.009),(0,0,1),
            ((0,.023),(.014,.025),(.021,.022),(.021,0)),15)
    for y in (-.031,-.010,.011,.032):
        tube(m,p["alloy"],[xy(.146,y,.012),xy(.264,y,.012)],.003,6)
    for x in (.035,.087):
        _panel(m,p["alloy"],xy,_ring_rect(x-.016,x+.016,-.025,.025,.006),.008,.016)


def _seating(m,p):
    x,z=.528,-.815
    _turned(m,p["alloy"],(x,SOLE,z),(0,1,0),((0,.151),(.015,.151),(.025,.132),(.026,.078),
            (.297,.074),(.306,.081),(.324,.081),(.335,.050)),24)
    _turned(m,p["steel"],(x,SOLE,z),(0,1,0),((.319,.046),(.416,.046),(.420,.102)),22)
    rounded_box(m,p["frame"],(x,.905,z),(.459,.061,.469),.023)
    rounded_box(m,p["vinyl"],(x,.995,z-.020),(.564,.153,.544),.070)
    seat_outline=_ring_rect(x-.250,x+.250,z-.257,z+.220,.076)
    tube(m,p["welt"],[(u,1.050,v) for u,v in seat_outline],.006,8,closed=True)
    # The wrap-around back rises on two yokes and tips aft above the shoulder.
    outline=_ring_rect(-.274,.274,1.034,1.489,.083,.073,steps=6)
    def back(u,y,depth):
        return x+u,y,z+.168+.206*(y-1.034)-.092*(abs(u)/.274)**2+depth
    for d,material in ((.0,"vinyl"),(.085,"liner")):
        normal_sign=1 if d else -1
        rows=[]
        for t in (0,.25,.5,.75,1):
            row=[]
            for u,y in outline:
                du=u*t
                normal=mul(unit((.184*du/.274**2,-.206,1)),normal_sign)
                row.append((back(du,lerp(1.276,y,t),d),normal))
            rows.append(row)
        for inner,outer in zip(rows,rows[1:]):
            for i in range(len(outline)):
                points,normals=zip(inner[i-1],outer[i-1],outer[i],inner[i])
                _face(m,p[material],points,(0,0,normal_sign),normals)
    for i in range(len(outline)):
        a,b=outline[i-1],outline[i]
        side=(b[1]-a[1],a[0]-b[0],0)
        _face(m,p["vinyl"],(back(*a,0),back(*b,0),back(*b,.085),back(*a,.085)),side)
    tube(m,p["welt"],[back(*q,.008) for q in outline],.006,7,closed=True)
    # The after shell carries the grab handle and a small chart pocket.
    handle=[back(-.154,1.393,.084),back(-.154,1.399,.131),back(-.134,1.403,.151),
            back(.134,1.403,.151),back(.154,1.399,.131),back(.154,1.393,.084)]
    tube(m,p["alloy"],handle,.012,10)
    tube(m,p["dark"],[back(-.104,1.403,.153),back(.104,1.403,.153)],.016,10)
    pocket=_ring_rect(-.171,.171,1.104,1.278,.035,.021)
    def pouch(u,y):
        dy=clamp((y-1.104)/.174)
        return back(u,y,.090+.028*(1-(u/.178)**2)*dy)
    for i in range(len(pocket)):
        _face(m,p["canvas"],(pouch(0,1.184),pouch(*pocket[i-1]),pouch(*pocket[i])),(0,0,1))
    tube(m,p["green"],[pouch(u,1.279) for u in samples(-.148,.148,.025)],.007,8)
    card=[back(-.089,1.274,.101),back(.069,1.274,.101),back(.064,1.305,.098),back(-.094,1.300,.098)]
    _face(m,p["land"],card,(0,0,1))
    for hand in (-1,1):
        u=x+hand*.274
        tube(m,p["alloy"],[(x+hand*.205,.925,z+.099),(u,.970,z+.104),
                           (u,1.166,z+.117),(u,1.188,z+.069),(u,1.188,z-.132)],.016,10)
        rounded_box(m,p["dark"],(u,1.193,z-.034),(.057,.039,.249),.016)
    foot=[(x-.208,.776,z-.016),(x-.235,.755,z-.213),(x-.215,.746,z-.271),
          (x+.216,.746,z-.271),(x+.235,.755,z-.213),(x+.209,.776,z-.016)]
    tube(m,p["steel"],foot,.016,10)
    tube(m,p["alloy"],[(x,.784,z),foot[0]],.018,8)
    tube(m,p["alloy"],[(x,.784,z),foot[-1]],.018,8)
    # Port settee base carries two ventilated dry lockers and chart storage.
    rounded_box(m,p["wood"],(-.899,.683,-.588),(.536,.432,1.709),.020)
    for zz in (-1.011,-.170):
        rounded_box(m,p["green"],(-.620,.693,zz),(.029,.334,.767),.013)
        tube(m,p["alloy"],[(-.602,.783,zz-.071),(-.580,.784,zz-.071),
                           (-.580,.784,zz+.071),(-.602,.783,zz+.071)],.008,8)
        rounded_box(m,p["canvas"],(-.902,.952,zz),(.578,.129,.820),.055)
        rim=_ring_rect(-1.165,-.639,zz-.385,zz+.385,.065)
        tube(m,p["deck"],[(u,.994,v) for u,v in rim],.005,7,closed=True)
    rounded_box(m,p["canvas"],(-1.161,1.208,-.595),(.111,.362,1.665),.047)


def _cleat(m,p,x,y,z):
    rounded_box(m,p["alloy"],(x,y+.010,z),(.078,.021,.235),.010)
    for dz in (-.058,.058):
        tube(m,p["steel"],[(x,y+.010,z+dz),(x,y+.081,z+dz*1.12)],.018,12)
    bar=[(x,y+.098,z-.150),(x,y+.088,z-.128),(x,y+.082,z-.080),
         (x,y+.080,z+.080),(x,y+.088,z+.128),(x,y+.098,z+.150)]
    tube(m,p["steel"],bar,.017,12)


def _bow_hatch(m,p):
    shape=(-.345,.345,-3.629,-3.028)
    outline=_ring_rect(*shape,.068,steps=6)
    def lid(k,dy):
        return [(x*k,_deck_y(-3.33+(z+3.33)*k,x*k)+dy,-3.33+(z+3.33)*k) for x,z in outline]
    profile=((1,0),(1,.042),(.976,.056),(.969,.068),(1.021,.075),
             (1.025,.100),(.975,.117))
    for (a,y),(b,v),material in zip(profile,profile[1:],("alloy","alloy","dark","milk","milk","milk")):
        lo,hi=lid(a,y),lid(b,v)
        for i in range(len(hi)):
            edge=(hi[i][2]-hi[i-1][2],.1,hi[i-1][0]-hi[i][0])
            _face(m,p[material],(lo[i-1],lo[i],hi[i],hi[i-1]),edge)
    peak=(0,_deck_y(-3.33,0)+.121,-3.33)
    hi=lid(.975,.117)
    for i in range(len(hi)):
        _face(m,p["grit"],(peak,hi[i-1],hi[i]),(0,1,0))
    for x in (-.205,.205):
        z=-3.592
        y=_deck_y(z,x)+.101
        rounded_box(m,p["alloy"],(x,y,z),(.112,.044,.107),.014)
        tube(m,p["steel"],[(x-.065,y+.015,z-.025),(x+.065,y+.015,z-.025)],.014,10)
    z=-3.111
    c=(0,_deck_y(z,0)+.122,z)
    _turned(m,p["alloy"],c,(0,1,0),((0,.042),(.005,.042),(.011,.034),(.011,0)),18)
    tube(m,p["frame"],[(-.030,c[1]+.014,z),(+.030,c[1]+.014,z)],.006,8)


def _heads(m,p):
    for h in (-1,1):
        points=[]
        for z in samples(-4.74,-.195,.145):
            w,_,_,_,y=_lines(z)
            x=max(.072,w-.071)
            lift=.604-.117*clamp((z+2.60)/2.40)
            points.append((h*(x-.027),y+lift,z))
        end=points[-1]
        for zz,dy in ((-.111,.475),(-.055,.430),(-.031,.368),(-.025,.075),(-.013,.018)):
            points.append((end[0],_deck_y(zz,abs(end[0]))+dy,zz))
        tube(m,p["steel"],points,.020,12)
        cable=[]
        for z in (-4.74,-4.24,-3.34,-2.24,-1.13,-.195):
            w,_,_,_,y=_lines(z)
            x=max(.072,w-.071)
            yy=y+.604-.117*clamp((z+2.60)/2.40)
            base=(h*x,_deck_y(z,x)+.003,z+.055)
            cap=(h*(x-.027),yy,z)
            rounded_box(m,p["alloy"],(base[0],base[1]+.007,base[2]),(.077,.025,.113),.012)
            tube(m,p["steel"],[base,cap],.0145,10)
            cable.append(_point(base,cap,.545))
        tube(m,p["alloy"],cable,.0065,8)
        for z in (-3.81,.184,3.83):
            w=_lines(z)[0]
            x=w-(.169 if z<0 else .086)
            _cleat(m,p,h*x,_deck_y(z,x)+.005,z)
        # A local boat name and its length badge on the pilothouse belt.
        n=unit((h,0,-.023))
        right=(n[2],0,-n[0])
        xy=_plane((h*1.247,1.350,-1.45),right,(0,1,0))
        plate=_ring_rect(-.483,.483,-.083,.083,.045)
        _panel(m,p["green"],xy,plate,-.010,.007)
        _label(m,"KELP SOUND  32","#e6e2bf",xy,0,0,.852,.100,.009)
    nose=[]
    for h in (-1,1):
        w,_,_,_,y=_lines(-4.74)
        nose.append((h*(w-.098),y+.604,-4.74))
    tube(m,p["steel"],[nose[0],(-.072,2.023,-4.838),(0,2.025,-4.858),
                       (.072,2.023,-4.838),nose[1]],.020,12)
    _bow_hatch(m,p)
    # Stem roller, pin and a chain stopper with a short, captive anchor chain.
    for x in (-.069,.069):
        _side_prism(m,p["alloy"],x-.012,x+.012,((1.458,-4.734),(1.522,-4.996),
                    (1.594,-5.012),(1.627,-4.953),(1.573,-4.704)))
    axle=(-.081,1.568,-4.944)
    _turned(m,p["dark"],axle,(1,0,0),((0,.041),(.025,.051),(.050,.038),(.108,.038),
            (.136,.051),(.158,.041)),16)
    rounded_box(m,p["frame"],(0,1.509,-4.664),(.118,.058,.142),.016)
    for j in range(7):
        z=-4.730+.045*j
        y=_deck_y(z,0)+.032
        _hoop(m,p["steel"],(0,y,z),(1 if j%2==0 else .22,.20 if j%2==0 else 1,0),
              .027,.006,12,6)
    _turned(m,p["alloy"],(0,_deck_y(-4.405,0),-4.405),(0,1,0),
            ((0,.074),(.018,.074),(.027,.053),(.027,.024),(.007,.024)),18)


def _holder(m,p,base,axis,length,r):
    _turned(m,p["steel"],base,axis,((0,r*.82),(.018,r),(length-.016,r),
            (length-.005,r*1.11),(length+.003,r*1.11),(length+.006,r*.88)),18)
    _turned(m,p["dark"],base,axis,((length+.006,r*.88),(length+.002,r*.77),
            (.019,r*.72),(.016,0)),18)


def _roof_gear(m,p):
    z=-1.674
    y=_roof_under(0,z)+.117
    _turned(m,p["alloy"],(0,y,z),(0,1,0),((0,.179),(.019,.179),(.030,.135),
            (.110,.126),(.128,.184),(.136,.225)),28)
    profile=((.126,0),(.126,.255),(.143,.314),(.169,.349),(.204,.365),
             (.233,.367),(.244,.366))
    _turned(m,p["milk"],(0,y,z),(0,1,0),profile,40)
    _turned(m,p["green"],(0,y,z),(0,1,0),((.242,.366),(.260,.367),(.268,.365)),40)
    _turned(m,p["milk"],(0,y,z),(0,1,0),((.267,.365),(.305,.356),(.341,.326),
            (.367,.260),(.383,.145),(.388,0)),40)
    # Forward-raked mast mounts on two feet; the loom exits through a roof gland.
    for x in (-.229,.229):
        foot=(x,_roof_under(x,-.455)+.117,-.455)
        rounded_box(m,p["alloy"],(x,foot[1]+.010,foot[2]),(.120,.024,.141),.011)
        tube(m,p["alloy"],[foot,(x*.79,3.027,-.502),(x*.26,3.318,-.641),
                           (0,3.355,-.680)],.026,12)
    tube(m,p["alloy"],[(0,_roof_under(0,-.85)+.111,-.85),(0,3.355,-.680)],.021,12)
    c=(0,3.334,-.680)
    _turned(m,p["frame"],c,(0,1,0),((0,.048),(.038,.054),(.047,.048)),16)
    _turned(m,p["lamp"],c,(0,1,0),((.044,.045),(.060,.048),(.103,.047),(.115,.033)),18)
    _turned(m,p["alloy"],c,(0,1,0),((.110,.044),(.124,.044),(.133,0)),18)
    ant=(.976,_roof_under(.976,-.308)+.117,-.308)
    _turned(m,p["alloy"],ant,(0,1,0),((0,.048),(.016,.052),(.031,.039),(.091,.027)),16)
    tube(m,p["milk"],[(ant[0],ant[1]+.071,ant[2]),(1.002,3.287,-.234),
                      (1.035,3.868,-.108)],.009,10)
    tube(m,p["alloy"],[(1.035,3.857,-.108),(1.053,4.136,-.049)],.0045,7)
    for h in (-1,1):
        x,z=h*1.309,-2.250
        y=_roof_under(x,z)+.117
        rounded_box(m,p["frame"],(x,y+.028,z),(.110,.057,.206),.022)
        ellipsoid(m,p["red" if h<0 else "navgreen"],(x+h*.013,y+.070,z-.012),
                  (.048,.046,.078),20,8)
        rounded_box(m,p["frame"],(x-h*.046,y+.068,z+.005),(.020,.084,.162),.009)
        rounded_box(m,p["alloy"],(x,y+.066,z+.078),(.112,.087,.021),.009)
    for x in (-1.005,1.005):
        for z in (.605,.842):
            y=_roof_under(x,z)+.117
            rounded_box(m,p["alloy"],(x,y+.010,z),(.107,.020,.096),.010)
            tube(m,p["alloy"],[(x,y,z),(x,2.827,z)],.023,12)
    for z in (.605,.842):
        tube(m,p["steel"],[(-1.045,2.828,z),(1.045,2.828,z)],.023,12)
    for x in (-.83,-.286,.286,.83):
        axis=unit((x*.185,.821,.490))
        root=(x,2.791,.677)
        _holder(m,p,root,axis,.348,.040)
        tube(m,p["alloy"],[(x,2.825,.605),add(root,mul(axis,.036))],.012,10)
        tube(m,p["alloy"],[(x,2.825,.839),add(root,mul(axis,.100))],.012,10)


def _cooler(m,p):
    x,z=-.951,1.350
    for xx in (x-.218,x+.218):
        for zz in (z-.280,z+.280):
            rounded_box(m,p["dark"],(xx,SOLE+.024,zz),(.078,.051,.081),.015)
    rounded_box(m,p["liner"],(x,.696,z),(.680,.417,.836),.062)
    rounded_box(m,p["dark"],(x,.891,z),(.686,.037,.847),.017)
    rounded_box(m,p["milk"],(x,.930,z),(.697,.078,.860),.034)
    _slab(m,p["grit"],_ring_rect(x-.303,x+.303,z-.366,z+.366,.063),.964,.971,.39)
    for zz in (z-.255,z+.255):
        rounded_box(m,p["alloy"],(x+.343,.875,zz),(.028,.127,.065),.012)
        tube(m,p["frame"],[(x+.362,.915,zz-.025),(x+.381,.900,zz-.025),
                           (x+.381,.856,zz-.025),(x+.381,.856,zz+.025),
                           (x+.381,.900,zz+.025),(x+.362,.915,zz+.025)],.0065,8)
        rounded_box(m,p["alloy"],(x-.337,.906,zz),(.032,.077,.113),.014)
    d=(x+.340,.585,z+.293)
    _turned(m,p["alloy"],d,(1,0,0),((-.008,.026),(.017,.027),(.023,.021),(.023,0)),14)
    # A recessed lift handle is bolted into the after face.
    tube(m,p["dark"],[(x-.128,.751,z+.401),(x-.128,.751,z+.443),
                      (x+.128,.751,z+.443),(x+.128,.751,z+.401)],.013,10)


def _fender(m,p,h,z,length):
    w,_,_,_,ys=_lines(z)
    axis=unit((h*.033,.998,-.050))
    base=(h*(w+.088),ys-length-.130,z)
    profile=((0,0),(.008,.045),(.038,.074),(.080,.088),(.106,.092),
             (length-.107,.092),(length-.079,.087),(length-.039,.069),
             (length-.016,.043),(length,.030))
    _turned(m,p["canvas"],base,axis,profile,24)
    for offset in (.079,length-.092):
        _turned(m,p["green"],base,axis,((offset,.085),(offset+.004,.092),
                (offset+.017,.092),(offset+.022,.087)),20)
    top=add(base,mul(axis,length))
    eye=add(top,mul(axis,.021))
    _hoop(m,p["canvas"],eye,(0,0,1),.023,.011,18,8)
    pad=(h*(w-.077),_deck_y(z+.052,w-.077)+.014,z+.052)
    _hoop(m,p["alloy"],pad,(1,0,0),.026,.007,16,7)
    fair=(h*(w+.033),ys+.024,z+.018)
    tube(m,p["rope"],[(pad[0],pad[1]+.014,pad[2]),fair,(h*(w+.088),ys-.021,z+.009),
         (eye[0]+h*.012,eye[1]+.016,eye[2]),(eye[0],eye[1],eye[2]-.012),
         (eye[0]-h*.011,eye[1]+.020,eye[2]),(h*(w+.080),ys-.011,z-.008),
         (fair[0],fair[1]+.001,fair[2]-.015),(pad[0],pad[1]+.016,pad[2]-.008)],.006,8)


def _pot_hauler(m,p):
    x,z=-1.302,3.235
    base=(x,SOLE,z)
    rounded_box(m,p["alloy"],(x,SOLE+.018,z),(.246,.040,.308),.018)
    for dx in (-.085,.085):
        for dz in (-.112,.112):
            m.cyl(p["steel"],(x+dx,SOLE+.042,z+dz),.016,.016,6)
    _turned(m,p["green"],base,(0,1,0),((.029,.081),(.059,.086),(.488,.073),
            (.510,.081),(.544,.079),(.549,.062)),24)
    _turned(m,p["alloy"],base,(0,1,0),((.516,.060),(.604,.058),(.629,.064),
            (.655,.064),(.663,.048),(.916,.047)),20)
    boom=[(x,1.093,z),(x,1.667,z),(-1.342,1.801,z),(-1.467,1.920,z),
          (-1.704,2.025,z),(-1.798,2.043,z)]
    tube(m,p["alloy"],boom,.043,14)
    tube(m,p["alloy"],[(x,1.491,z),(-1.452,1.758,z),(-1.658,1.895,z),
                       (-1.765,2.028,z)],.023,12)
    for dx in (-1,1):
        m.profile(p["alloy"],[(x+.041*dx,SOLE+.044),(x+.112*dx,SOLE+.044),
                  (x+.045*dx,SOLE+.252)],z-.011,z+.011)
    # Hydraulic drum, two flanges, the motor, its oil lines and the actual warp.
    drum=(-1.370,1.414,3.105)
    axis=(0,0,1)
    _turned(m,p["steel"],drum,axis,((0,.052),(.049,.052),(.058,.136),
               (.072,.145),(.087,.139),(.095,.084),(.251,.084),(.259,.139),
               (.272,.145),(.286,.134),(.293,.054),(.317,.045),(.317,0)),24)
    motor=(drum[0],drum[1],2.922)
    _turned(m,p["green"],motor,axis,((0,0),(0,.061),(.013,.079),(.146,.079),(.176,.061),
               (.193,.053)),20)
    for off in (.029,.061,.093,.125):
        _turned(m,p["alloy"],motor,axis,((off,.077),(off+.003,.086),
                  (off+.011,.086),(off+.014,.077)),18)
    for dx in (-.027,.023):
        cable=[(motor[0]+dx,1.402,2.923),(motor[0]+dx,1.386,2.871),(x+dx,1.291,2.890),
               (x+dx,1.193,3.020),(x+.045+dx,1.096,3.174),(x+.047+dx,.985,3.185)]
        tube(m,p["dark"],cable,.011,8)
        _turned(m,p["brass"],cable[-1],(0,1,0),((-.011,.016),(.011,.016),(.022,.012)),8)
    rope=[]
    turns=7.68
    for j in range(103):
        f=j/102
        a=-1.00+tau*(f-1)*turns
        rope.append((drum[0]+.092*cos(a),drum[1]+.092*sin(a),drum[2]+lerp(.102,.244,f)))
    # The sheave groove sits in the same vertical plane as the outboard winding.
    sheave=(-1.804,2.027,3.349)
    for dz in (-.034,.034):
        cheek=(sheave[0],sheave[1],sheave[2]+dz)
        m.profile(p["alloy"],[(-1.839,2.045),(-1.819,1.987),(-1.748,1.996),
                  (-1.681,2.037),(-1.692,2.077),(-1.791,2.076)],cheek[2]-.008,cheek[2]+.008)
    _turned(m,p["brass"],sheave,axis,((-.031,0),(-.031,.080),(-.026,.091),(-.019,.091),
               (0,.076),(.019,.091),(.026,.091),(.031,.080),(.031,0)),24)
    _turned(m,p["steel"],sheave,axis,((-.052,.021),(.042,.021),(.043,.029),
               (.050,.029),(.052,0)),12)
    rope.extend([(drum[0]+.100,1.431,sheave[2]),(-1.594,1.836,sheave[2])])
    for t in samples(.660,pi+.135,.14):
        rope.append((sheave[0]+.084*cos(t),sheave[1]+.084*sin(t),sheave[2]))
    anchor=(-1.630,1.020,3.761)
    rope.extend([(-1.846,1.833,3.445),(-1.720,1.293,3.662),anchor])
    tube(m,p["rope"],rope,.009,8)
    _hoop(m,p["steel"],anchor,(1,0,0),.028,.009,16,8)
    rounded_box(m,p["alloy"],(-1.580,.999,3.763),(.142,.033,.100),.012)
    # Two distinct lever detents on the operator-facing side of the pedestal.
    rounded_box(m,p["frame"],(-1.236,1.253,3.194),(.110,.114,.133),.016)
    tube(m,p["steel"],[(-1.191,1.262,3.197),(-1.141,1.300,3.197)],.009,8)
    ellipsoid(m,p["orange"],(-1.135,1.305,3.197),(.016,.017,.016),12,6)


def _boarding(m,p):
    outline=_ring_rect(.198,1.348,4.524,5.085,.103,steps=6)
    _slab(m,p["alloy"],outline,.289,.332)
    for z in (4.651,4.802,4.953):
        _slab(m,p["grit"],_ring_rect(.252,1.290,z-.059,z+.059,.035),.332,.340,.31)
    for x in (.352,1.161):
        tube(m,p["steel"],[(x,-.052,4.508),(x,.005,4.641),(x,.287,4.990)],.027,12)
        m.box(p["alloy"],(x,.264,4.967),(.077,.086,.146))
    for x in (.547,1.006):
        rounded_box(m,p["alloy"],(x,.352,4.898),(.083,.030,.102),.013)
        path=[(x,.348,4.890),(x,.470,4.890),(x,.501,4.906),(x,.514,4.939),
              (x,.515,5.036),(x,.505,5.075),(x,.482,5.092),(x,-.450,5.095)]
        tube(m,p["steel"],path,.018,12)
        tube(m,p["dark"],[(x,-.461,5.095),(x,-.423,5.095)],.020,10)
    for y in (-.407,-.153,.101,.357):
        tube(m,p["steel"],[(.548,y,5.095),(1.006,y,5.095)],.016,10)
        rounded_box(m,p["dark"],(.776,y+.011,5.093),(.369,.023,.052),.009)
    # Wet exhaust with a bronze flange and a deep, turned-down internal sleeve.
    c=(-1.035,.162,4.553)
    axis=unit((0,-.110,.994))
    _turned(m,p["brass"],c,axis,((-.031,.086),(.005,.096),(.017,.095),(.022,.082),
            (.086,.077),(.090,.071)),24)
    _turned(m,p["dark"],c,axis,((.090,.071),(.084,.063),(-.019,.063),(-.019,0)),20)


def _working_deck(m,p):
    _cooler(m,p)
    _pot_hauler(m,p)
    _boarding(m,p)
    for h in (-1,1):
        for z in (1.84,2.77,3.68):
            w,_,_,_,ys=_lines(z)
            iw=w-_cap_width(z)
            outline=[(h*(iw+.025),SOLE+.010),(h*(iw-.051),SOLE+.010),
                     (h*(iw-.056),SOLE+.096),(h*(iw-.012),ys-.063),(h*(iw+.015),ys-.032)]
            m.profile(p["alloy"],outline,z-.018,z+.018)
        for z in ((1.906,2.586) if h < 0 else (1.403,2.240,3.434)):
            w=_lines(z)[0]
            base=(h*(w-.094),_deck_y(z,w-.094)-.076,z)
            axis=unit((h*.120,.974,.205))
            _holder(m,p,base,axis,.112,.032)
            _turned(m,p["alloy"],base,axis,((.067,.038),(.079,.060),(.084,.059),
                    (.084,.032)),16)
        for z in (1.530,2.440,3.320):
            w,_,_,_,ys=_lines(z)
            iw=w-_cap_width(z)
            a,b=z-.302,z+.302
            aa=(_lines(a)[0]-_cap_width(a),_lines(a)[4])
            bb=(_lines(b)[0]-_cap_width(b),_lines(b)[4])
            tube(m,p["green"],[(h*(aa[0]+.005),aa[1]-.146,a),
                  (h*(iw-.007),ys-.144,z),(h*(bb[0]+.005),bb[1]-.146,b)],.028,10)
    for h,z,length in ((1,1.842,.433),(1,3.075,.473),(-1,2.056,.447)):
        _fender(m,p,h,z,length)


def _screw(m,p,hub,axis):
    right,up=_RIGHT,cross(axis,_RIGHT)
    def blade(t,s,side,angle):
        r=.046+.223*t
        width=(.043+.078*sin(pi*.83*t))*(1-.965*t**7)
        skew=.69*t+(s-.46)*width/r
        polar=angle+skew
        pitch=width*(s-.46)*(1.08-.53*t)+.024*t
        crown=.009*sin(pi*s)*sin(pi*t)
        thick=.009*(1-.65*t)*(1-.965*t**7)*(.12+.88*sin(pi*s))
        along=pitch+crown+side*thick
        return add(hub,add(mul(axis,along),add(mul(right,r*cos(polar)),mul(up,r*sin(polar)))))
    tv=(0,.10,.20,.30,.40,.50,.60,.70,.78,.85,.90,.935,.96,.98,1.)
    sv=samples(0,1,.125)
    for i in range(4):
        angle=tau*i/4+.37
        for side in (-1,1):
            rows=[]
            for t in tv:
                row=[]
                for s in sv:
                    dt=sub(blade(min(1,t+.0001),s,side,angle),blade(max(0,t-.0001),s,side,angle))
                    ds=sub(blade(t,min(1,s+.0001),side,angle),blade(t,max(0,s-.0001),side,angle))
                    n=unit(cross(dt,ds))
                    if dot(n,axis)*side<0:
                        n=mul(n,-1)
                    row.append((blade(t,s,side,angle),n))
                rows.append(row)
            for a,b in zip(rows,rows[1:]):
                for j in range(len(sv)-1):
                    pts,ns=zip(a[j],b[j],b[j+1],a[j+1])
                    _face(m,p["brass"],pts,ns[0],ns)
        boundary=[(t,0) for t in tv]+[(1,s) for s in sv[1:]]+[(t,1) for t in reversed(tv[:-1])]
        for (t,s),(v,w) in zip(boundary,boundary[1:]):
            a,b=blade(t,s,1,angle),blade(v,w,1,angle)
            c,d=blade(v,w,-1,angle),blade(t,s,-1,angle)
            _face(m,p["brass"],(a,b,c,d),cross(sub(b,a),axis))


def _running_gear(m,p):
    axis=unit((0,-.170,1))
    root=(0,-.487,2.055)
    tube(m,p["steel"],[root,add(root,mul(axis,1.883))],.027,16)
    _turned(m,p["bottom"],root,axis,((.370,.082),(.555,.076),(.715,.049),(.735,.045),
            (.757,.032)),20)
    bearing=add(root,mul(axis,1.514))
    _turned(m,p["brass"],bearing,axis,((-.087,.034),(-.078,.051),(.076,.051),
            (.090,.040),(.090,.030)),18)
    for h in (-1,1):
        a=(h*.279,-.398,3.413)
        m.beam(p["bottom"],a,(h*.031,bearing[1]+.029,bearing[2]),.040,.085)
    hub=add(root,mul(axis,1.825))
    _turned(m,p["brass"],hub,axis,((-.110,.025),(-.105,.039),(-.082,.056),(.056,.057),
            (.083,.047),(.150,.025),(.168,0)),24)
    _screw(m,p,hub,axis)

    # Balanced cast rudder. A teardrop section thins both downwards and aft.
    y_rows=((-1.099,4.160,4.414,.020),(-1.076,4.107,4.489,.029),
            (-.839,4.087,4.544,.039),(-.632,4.101,4.578,.043),(-.585,4.142,4.535,.039))
    rows=[]
    for y,front,aft,half in y_rows:
        ring=[]
        for t in samples(0,1,.125):
            ring.append((half*(.08+sin(pi*t**.68)**.76),y,lerp(front,aft,t)))
        for t in reversed(samples(0,1,.125)):
            ring.append((-half*(.08+sin(pi*t**.68)**.76),y,lerp(front,aft,t)))
        rows.append(ring)
    for before,after in zip(rows,rows[1:]):
        for i in range(len(after)):
            tangent=sub(after[i],after[i-1])
            _face(m,p["bottom"],(before[i-1],before[i],after[i],after[i-1]),cross((0,1,0),tangent))
    for ring,side in ((rows[0],-1),(rows[-1],1)):
        c=(0,ring[0][1],(min(p[2] for p in ring)+max(p[2] for p in ring))/2)
        for i in range(len(ring)):
            _face(m,p["bottom"],(c,ring[i-1],ring[i]),(0,side,0))
    _turned(m,p["alloy"],(0,-.606,4.229),(0,1,0),((0,.027),(.197,.027),(.216,.041)),18)
    _turned(m,p["brass"],(0,-.517,4.229),(0,1,0),((0,.032),(.018,.056),(.076,.071),(.089,.087)),18)
    _side_prism(m,p["bottom"],-.044,.044,((-.376,1.212),(-.701,1.515),(-.767,2.023),
                (-.762,2.418),(-.687,2.670),(-.491,2.792)))


def _wall_box(x0,z0,x1,z1,y0,y1,thickness):
    return (((x0+x1)/2,(y0+y1)/2,(z0+z1)/2),(thickness,y1-y0,dist((x0,z0),(x1,z1))),
            degrees(atan2(x1-x0,z1-z0)))


COLLIDERS = [
    ((0,SOLE-.134,.921),(2.656,.268,7.116),0),
    ((0,.026,.880),(1.926,.618,7.022),0),
    ((0,-.375, .445),(.778,.584,6.723),0),
    ((0, .878,-2.974),(2.152,.704,.708),0),
    ((0,1.018,-3.597),(1.532,.499,.560),0),
    ((0,1.123,-4.063),(.965,.429,.397),0),
    ((0,1.214,-4.456),(.441,.322,.360),0),
    ((0,2.651,-1.035),(2.506,.121,3.519),0),
    ((-.772,1.448,DOOR_Z+.035),(.987,1.958,.113),0),
    (( .974,1.465,DOOR_Z),(.606,1.996,.069),0),
    (( .179,2.490,DOOR_Z),(.993,.193,.072),0),
    (( .003,1.355,-2.138),(2.267,.531,.904),0),
    (( .528,.978,-.835),(.552,.177,.537),0),
    (( .528,1.258,-.595),(.538,.452,.085),0),
    ((-.904,.745,-.591),(.562,.552,1.667),0),
    ((-.951,.715,1.350),(.677,.495,.849),0),
    ((-1.302,.951,3.235),(.142,.969,.155),0),
    ((-.533,.749,4.557),(1.719,.527,.102),0),
    ((1.351,.748,4.555),(.203,.530,.099),0),
    ((1.229,.762,4.066),(.080,.487,.849),0),
    ((.778,.313,4.806),(1.112,.055,.557),0),
]
for _h in (-1,1):
    for _a,_b in zip(_HOUSE,_HOUSE[1:]):
        COLLIDERS.append(_wall_box(_h*_a[0],_a[2],_h*_b[0],_b[2],SOLE,2.557,.049))
    for _a,_b in zip((.778,1.433,3.03,4.061),(1.433,3.03,4.061,4.559)):
        COLLIDERS.append(_wall_box(_h*(_lines(_a)[0]-.092),_a,_h*(_lines(_b)[0]-.092),_b,
                                   SOLE,min(_lines(_a)[4],_lines(_b)[4]),.133))
COLLIDERS = [(_at_waterline(center), size, yaw) for center,size,yaw in COLLIDERS]


def build(m):
    m=_StationModel(m)
    p=_materials(m)
    _shell(m,p)
    _deck(m,p)
    _house(m,p)
    _helm(m,p)
    _seating(m,p)
    _heads(m,p)
    _roof_gear(m,p)
    _working_deck(m,p)
    _running_gear(m,p)
