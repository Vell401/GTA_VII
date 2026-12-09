"""Isla Twin 54, a solar-roof power cat for Luma Bay.

The design waterplane is Y=0. Stations run aft. Each demi-hull has its own
fairbody, inset cabin ports, shaft line, rudder and stepped bathing stern.
"""
from functools import lru_cache
from math import atan, cos, pi, sin, tau

from architecture.geometry import polygon
from vehicles.geometry import Profile, add, clamp, cross, divisions, dot, lerp, mul, samples, smooth, sub, unit
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Isla Twin 54"
CATEGORY = "Яхты"
SOLE = 1.50
DECK_PROBE = (.39, SOLE, 4.96)
DETAIL_VIEW = ((.75, 3.05, 3.50), (-.33, 2.26, -.78))

# Distance from centerline, half breadth, sheer and keel on the design body.
STATIONS = Profile([
    (-8.13, 2.78, .022, 1.68, -.11),
    (-7.79, 2.75, .163, 1.68, -.40),
    (-7.12, 2.72, .382, 1.64, -.64),
    (-6.14, 2.68, .630, 1.57, -.82),
    (-5.08, 2.64, .815, 1.52, -.96),
    (-3.81, 2.61, .937, SOLE, -1.05),
    (-1.20, 2.61, .986, SOLE, -1.085),
    ( 1.92, 2.62, .982, SOLE, -1.00),
    ( 4.58, 2.65, .954, SOLE, -.80),
    ( 5.18, 2.66, .933, 1.286, -.72),
    ( 5.62, 2.66, .919, 1.103, -.64),
    ( 6.06, 2.67, .905, .924, -.55),
    ( 6.50, 2.67, .893, .750, -.47),
    ( 6.94, 2.67, .878, .570, -.39),
    ( 7.40, 2.67, .864, .397, -.31),
    ( 7.82, 2.67, .823, .369, -.24),
    ( 8.11, 2.67, .733, .357, -.17),
])
lines = lru_cache(maxsize=1024)(STATIONS)
SECTION = Profile([(0, 0), (.035, .213), (.095, .420), (.18, .627),
                   (.30, .811), (.42, .914), (.60, .974), (.82, 1), (.95, 1.004), (1, .990)])
section_breadth = lru_cache(maxsize=4096)(SECTION)
STEPS = ((4.58, 5.18, SOLE), (5.18, 5.62, 1.322), (5.62, 6.06, 1.145),
         (6.06, 6.50, .968), (6.50, 6.94, .791), (6.94, 7.40, .614), (7.40, 8.11, .437))
PORTS = ((-5.62, -2.97), (-2.70, .29), (.68, 3.31))
DECK_FRONT, DECK_AFT = -5.20, 5.12


def _palette(m):
    finishes = {
        "salt": ("Sea salt Awlgrip", "#e7ebe1", .225, .10),
        "wing": ("Chalk pearl mouldings", "#f0eee3", .295, .07),
        "lagoon": ("Lagoon blue enamel", "#438987", .26, .21),
        "cove": ("Deep petrol boot top", "#254f59", .28, .17),
        "bottom": ("Blue black antifouling", "#293e49", .70, .025),
        "silk": ("Satin fluted aluminum", "#afbdbb", .29, .73),
        "bronze": ("Silicon bronze", "#ac8450", .33, .72),
        "rubber": ("Graphite seals and machinery", "#2c3739", .71, .05),
        "frame": ("Dark anodized marine frames", "#35474c", .31, .68),
        "port": ("Deep hull port glass", "#4d7480", .13, .20, 0, .52),
        "glaze": ("Pale lagoon laminated glazing", "#94bfc0", .112, .11, 0, .235),
        "solar": ("Solar module encapsulant", "#233540", .28, .17),
        "cell": ("Indigo silicon strings", "#294256", .31, .37),
        "cell2": ("Blue graphite silicon strings", "#2d4556", .31, .37),
        "solar_glass": ("Solar cover glass", "#7da5b7", .115, .16, 0, .125),
        "teak": ("Honey deck teak", "#b8a17e", .57),
        "teak2": ("Blonde deck teak", "#bea886", .57),
        "edge": ("Oiled teak cover boards", "#a68a67", .49),
        "caulk": ("Fawn deck compound", "#756953", .79),
        "wood": ("Warm quarter sawn oak", "#af8863", .45, .012, 0, 1, "wood"),
        "linen": ("Undyed sailcloth upholstery", "#e2d9bf", .79),
        "flax": ("Oyster cushion welting", "#bfae8d", .69),
        "clay": ("Cantaloupe seat twill", "#c48460", .75),
        "sage": ("Eucalyptus seat twill", "#86aaa0", .77),
        "net": ("Hemp coloured polyester braid", "#908d77", .83),
        "chart": ("E ink marine chart", "#42787d", .23, .11, .30),
        "dial": ("Seafoam instrument legend", "#a7d4be", .36, .05, .28),
        "light": ("Warm opal lens", "#f5d6a5", .23, .03, .52),
        "red": ("Ruby port optic", "#ec4f47", .19, .08, .9),
        "green": ("Emerald starboard optic", "#43c680", .19, .08, .9),
    }
    return {key: m.mat(*description) for key, description in finishes.items()}


def _face(m, mat, points, outward, normals=None):
    keep = []
    for i, point in enumerate(points):
        if not keep or point != points[keep[-1]]:
            keep.append(i)
    if len(keep) > 1 and points[keep[0]] == points[keep[-1]]:
        keep.pop()
    if len(keep) < 3:
        return
    a, b, c = (points[i] for i in keep[:3])
    if dot(cross(sub(b, a), sub(c, a)), outward) < 0:
        keep.reverse()
    m._face(mat, [points[i] for i in keep], normals=[normals[i] for i in keep] if normals else None)


def _strip(m, mat, rows, facing):
    for a, b in zip(rows, rows[1:]):
        for j in range(len(a)-1):
            _face(m, mat, [a[j], b[j], b[j+1], a[j+1]], facing)


def _across(m, mat, zy, x0, x1):
    """Extrude a side elevation between two X planes."""
    ring, tris = polygon(zy)
    lo, hi = ([(x, y, z) for z, y in ring] for x in (x0, x1))
    for a, b, c in tris:
        m.tri(mat, lo[a], lo[b], lo[c])
        m.tri(mat, hi[c], hi[b], hi[a])
    for i in range(len(ring)):
        m.quad(mat, hi[i-1], hi[i], lo[i], lo[i-1])


def _rect(width, length, radius, count=3):
    radius = min(width * .49, length * .49, radius)
    result = []
    for a, sx, sz in ((0, 1, 1), (pi/2, -1, 1), (pi, -1, -1), (3*pi/2, 1, -1)):
        for j in range(count+1):
            v = a + j*pi/(2*count)
            result.append((sx*(width/2-radius)+radius*cos(v), sz*(length/2-radius)+radius*sin(v)))
    return result


def _turn(x, z, angle):
    return x*cos(angle)+z*sin(angle), z*cos(angle)-x*sin(angle)


def _slab(m, mat, center, size, radius, bevel, angle=0, piping=None, pitch=0):
    """Low, plan-rounded joinery or upholstery, with an independent edge roll."""
    x, y, z = center
    w, h, length = size
    bevel = min(bevel, h*.45, w*.20, length*.20)
    levels = ((bevel, -h/2), (.22*bevel, -h/2+.24*bevel), (0, -h/2+bevel),
              (0, h/2-bevel), (.22*bevel, h/2-.24*bevel), (bevel, h/2))
    if not bevel:
        levels = ((0, -h/2), (0, h/2))
    rows = []
    for inset, lift in levels:
        ring = []
        for u, v in _rect(w-2*inset, length-2*inset, max(.002, radius-inset)):
            dx, dz = _turn(u, v, angle)
            ring.append((x+dx, y+lift+v*pitch, z+dz))
        rows.append(ring)
    for lo, hi in zip(rows, rows[1:]):
        for i in range(len(lo)):
            outward = ((lo[i-1][0]+lo[i][0])*.5-x, 0, (lo[i-1][2]+lo[i][2])*.5-z)
            _face(m, mat, (lo[i-1], hi[i-1], hi[i], lo[i]), outward)
    for ring, sign in ((rows[0], -1), (rows[-1], 1)):
        for i in range(len(ring)):
            _face(m, mat, ((x, y+sign*h/2, z), ring[i-1], ring[i]), (0, sign, 0))
    if piping:
        tube(m, piping, rows[-2], .008, 5, True)


def _skin(hull, side, z, t, recess=0):
    axis, breadth, sheer, keel = lines(z)
    # The outer shoulder is fuller, and the immersed bow leads the deck stem.
    fair = section_breadth(t)[0] * (1 + hull*side*.025*sin(pi*t))
    rake = -.19*(1-smooth(-8.13, -5.2, z))*(1-t) + .065*smooth(6.7, 8.11, z)*(1-t)
    y = sheer if t == 1 else lerp(keel, sheer, t)
    return hull*axis + side*(breadth*fair-recess), y, z+rake


def _t(z, y):
    _, _, top, keel = lines(z)
    return (y-keel)/(top-keel)


def _skin_normal(hull, side, z, t):
    dt = sub(_skin(hull, side, z, min(1,t+.0004)), _skin(hull, side, z, max(0,t-.0004)))
    dz = sub(_skin(hull, side, min(8.11,z+.0004), t), _skin(hull, side, max(-8.13,z-.0004), t))
    return mul(unit(cross(dt, dz)), side)


def _port_edges(a, b, z):
    flare = smooth(a, a+.40, z) * (1-smooth(b-.33, b, z))
    datum = lerp(.850, .899, (z-a)/(b-a))
    return datum-.061-.198*flare, datum+.046+.137*flare


def _demihull(m, p, hull):
    stations = divisions([*STATIONS.z, *[v for a,b in PORTS for v in (a,a+.16,a+.40,b-.33,b-.13,b)]], .32)
    for side in (-1, 1):
        outward = (side, 0, 0)
        def band(zs, low, high, count, material):
            rows, normals = [], []
            for z in zs:
                ts = [lerp(low(z), high(z), j/count) for j in range(count+1)]
                rows.append([_skin(hull,side,z,t) for t in ts])
                normals.append([_skin_normal(hull,side,z,t) for t in ts])
            for i, (row, next_row) in enumerate(zip(rows,rows[1:])):
                for j in range(count):
                    _face(m,p[material], (row[j],next_row[j],next_row[j+1],row[j+1]), outward,
                          (normals[i][j],normals[i+1][j],normals[i+1][j+1],normals[i][j+1]))

        band(stations, lambda z: 0, lambda z: _t(z,.018), 10, "bottom")
        band(stations, lambda z: _t(z,.018), lambda z: _t(z,.122), 1, "lagoon")
        band(stations, lambda z: _t(z,.122), lambda z: _t(z,.162), 1, "cove")
        if side != hull:
            band(stations, lambda z: _t(z,.162), lambda z: 1, 5, "salt")
        else:
            last = STATIONS.z[0]
            for a,b in (*PORTS, (STATIONS.z[-1],STATIONS.z[-1])):
                band([z for z in stations if last <= z <= a], lambda z: _t(z,.162), lambda z: 1, 5, "salt")
                if a == b:
                    break
                zs = [z for z in stations if a <= z <= b]
                low = lambda z: _t(z,_port_edges(a,b,z)[0])
                high = lambda z: _t(z,_port_edges(a,b,z)[1])
                band(zs, lambda z: _t(z,.162), low, 3, "salt")
                band(zs, high, lambda z: 1, 2, "salt")

                def port(z, v, recess):
                    return _skin(hull,side,z,lerp(low(z),high(z),v),recess)
                for v in (0,1):
                    for d,e,mat in ((0,.019,"silk"),(.019,.084,"rubber")):
                        _strip(m,p[mat],[[port(z,v,d),port(z,v,e)] for z in zs],(side*.1,1-2*v,0))
                    tube(m,p["frame"],[port(z,v,.017) for z in zs],.012,8)
                for z, inward in ((a,1),(b,-1)):
                    _face(m,p["rubber"],[port(z,0,0),port(z,1,0),port(z,1,.085),port(z,0,.085)],(0,0,inward))
                _strip(m,p["port"],[[port(z,0,.083),port(z,1,.083)] for z in zs],outward)
                _strip(m,p["wood"],[[port(z,0,.26),port(z,.28,.26)] for z in zs],outward)
                _strip(m,p["cove"],[[port(z,.28,.26),port(z,1,.26)] for z in zs],outward)
                mid = (a+b)*.5
                _strip(m,p["frame"],[[port(mid-.035+.12*v,v,.073),port(mid+.035+.12*v,v,.073)]
                                      for v in (0,1)],outward)
                last = b

        # Rub strakes finish in capped noses at the bathing platforms.
        rail_z = divisions([-7.80,-7.12,-6.14,-5.08,-3.81,-1.2,1.92,4.58],.55)
        tube(m,p["cove"],[_skin(hull,side,z,.965,-.002) for z in rail_z],.029,9)
        tube(m,p["silk"],[_skin(hull,side,z,.967,-.027) for z in rail_z],.011,6)
    for z, outward in ((-8.13,(0,0,-1)), (8.11,(0,0,1))):
        for lower, upper, key in ((0,_t(z,.018),"bottom"),(_t(z,.018),_t(z,.122),"lagoon"),
                                  (_t(z,.122),_t(z,.162),"cove"),(_t(z,.162),1,"salt")):
            ts = samples(lower,upper,.065)
            _strip(m,p[key], [[_skin(hull,-1,z,t),_skin(hull,1,z,t)] for t in ts],outward)


def _deck_limits(hull,z):
    return _skin(hull,-1,z,1)[0], _skin(hull,1,z,1)[0]


def _laid(m,p,zs,limits,level,planks):
    """Trim the laid field, seams and cover boards to the same changing deck edge."""
    def widths(z):
        left, right = limits(z)
        span = right-left
        edge = min(.085,span*.085)
        start, end = left+edge, right-edge
        pitch = (end-start)/planks
        seam = min(.0072,pitch*.13)
        cuts = [left,start]
        for i in range(planks):
            x = start+i*pitch
            cuts.extend((x+seam, x+pitch))
        cuts.append(right)
        return cuts
    materials = ["edge"]
    for j in range(planks):
        materials.extend(("caulk", "teak2" if (j*5)%9 < 3 else "teak"))
    materials.append("edge")
    for j,mat in enumerate(materials):
        splits = list(zs)
        ends = []
        if mat in ("teak","teak2"):
            start = -8.13 + ((j//2)%4)*.77
            for n in range(6):
                mark = start+n*3.06
                if zs[0]+.02 < mark < zs[-1]-.02:
                    splits.extend((mark,mark+.007))
                    ends.append(mark)
        rows = []
        for z in sorted(set(splits)):
            a,b = widths(z)[j:j+2]
            rows.append(((a,level(z),z),(b,level(z),z)))
        for lo,hi in zip(rows,rows[1:]):
            key = "caulk" if lo[0][2] in ends else mat
            _face(m,p[key],(lo[0],lo[1],hi[1],hi[0]),(0,1,0))


def _bridge_width(z):
    return _skin(1,-1,z,1)[0]


def _bridge(m,p):
    zs = divisions([DECK_FRONT,-3.81,-1.2,1.92,4.58,DECK_AFT], .46)
    def under(f,z):
        # The tunnel crown rises away from the hull landings.
        y = 1.159-.283*abs(f)**2.1 + .048*(1-smooth(-5.20,-3.0,z))
        return f*(_bridge_width(z)+.055), y, z
    def rim(f,z):
        return f*_bridge_width(z), SOLE, z
    fs = samples(-1,1,.125)
    _strip(m,p["wing"],[[under(f,z) for f in fs] for z in zs],(0,-1,0))
    for z, facing in ((DECK_FRONT,(0,0,-1)), (DECK_AFT,(0,0,1))):
        _strip(m,p["salt"],[[under(f,z),rim(f,z)] for f in fs],facing)
        tube(m,p["lagoon"],[(f*_bridge_width(z),SOLE-.077,z+(1 if z>0 else -1)*.008) for f in fs],.026,9)
    _laid(m,p,zs,lambda z:(-_bridge_width(z),_bridge_width(z)),lambda z:SOLE,24)
    # Transverse joints in the tunnel are moulded channels on the actual camber.
    for z in (-4.44,-1.9,.65,3.23,4.70):
        tube(m,p["salt"],[add(under(f,z),(0,.006,0)) for f in fs],.044,8)
    for hull in (-1,1):
        limits = lambda z: _deck_limits(hull,z)
        zs = divisions([z for z in STATIONS.z if z <= 4.58],.54)
        _laid(m,p,zs,limits,lambda z:lines(z)[2],13)
        previous = SOLE
        for a,b,top in STEPS:
            zs = samples(a,b,.30)
            for side in (-1,1):
                _strip(m,p["salt"],[[(_skin(hull,side,z,1)), (_skin(hull,side,z,1)[0],top,z)]
                                     for z in zs],(side,0,0))
            left,right = limits(a)
            if previous > top:
                _face(m,p["wing"],[(left,top,a),(right,top,a),(right,previous,a),(left,previous,a)],(0,0,1))
                x = hull*lines(a)[0]
                rounded_box(m,p["frame"],(x,previous-.095,a+.009),(.275,.049,.022),.009)
                m.box(p["light"],(x,previous-.093,a+.022),(.203,.018,.008))
            _laid(m,p,zs,limits,lambda z:top,13)
            left,right = limits(b)
            tube(m,p["edge"],[(left+.025,top-.009,b-.012),(right-.025,top-.009,b-.012)],.017,8)
            previous = top
        left,right = limits(8.11)
        _face(m,p["salt"],[(left,lines(8.11)[2],8.11),(right,lines(8.11)[2],8.11),
                           (right,previous,8.11),(left,previous,8.11)],(0,0,1))


def _propulsion(m,p,hull):
    x = hull*2.67
    axis = unit((0,-.179,1))
    up = unit((0,1,.179))
    center = (x,-.987,6.12)
    tube(m,p["silk"],[(x,-.62,4.07),add(center,mul(axis,.07))],.049,14)
    bearing = add(center,mul(axis,-.34))
    for side in (-1,1):
        m.beam(p["bronze"],(x+side*.31,-.39,5.02),bearing,.079,.13)
    tube(m,p["bronze"],[add(bearing,mul(axis,-.15)),add(bearing,mul(axis,.16))],.088,16)
    ellipsoid(m,p["bronze"],center,(.123,.125,.203),22,10)
    # Four blades have independent pressure and suction faces. The twin screws
    # turn in opposite directions and the shaft bearings sit forward of the hubs.
    for blade in range(4):
        rows = []
        for r,chord,sweep in ((.09,.090,-.14),(.16,.18,-.08),(.26,.232,.02),
                              (.345,.217,.17),(.405,.151,.30),(.431,.052,.39)):
            row = []
            for f,thickness in ((-.5,0),(-.28,.022),(.15,.021),(.5,0),(.15,-.013),(-.28,-.015)):
                a = blade*pi/2 + hull*(sweep+atan(f*chord/r))
                radial = add((cos(a)*r,0,0),mul(up,sin(a)*r))
                row.append(add(center,add(radial,mul(axis,f*chord*(.60-.68*r)+thickness))))
            rows.append(row)
        for lo,hi in zip(rows,rows[1:]):
            for j in range(len(lo)):
                k = (j+1)%len(lo)
                outward = axis if j < 3 else mul(axis,-1)
                _face(m,p["bronze"],(lo[j],hi[j],hi[k],lo[k]),outward)
        _face(m,p["bronze"],rows[-1],sub(rows[-1][0],center))
    # Aft of each screw sits a separate foil with a rounded nose and fine tail.
    tube(m,p["silk"],[(x,-.31,6.87),(x,-.79,6.87)],.049,14)
    prism = [(6.70,-.54),(7.13,-.54),(7.23,-1.11),(7.04,-1.22),(6.76,-1.17)]
    _across(m,p["bottom"],prism,x-.038,x+.038)
    tube(m,p["bottom"],[(x,-.55,6.71),(x,-1.16,6.77)],.042,10)


def _net_at(side,u,v):
    z = lerp(-7.23+.085*u, DECK_FRONT-.073, v)
    outer = _skin(1,-1,z,1)[0]-.063
    y = lerp(1.626, SOLE-.007, v) + .018*u - .174*sin(pi*u)*sin(pi*v)
    return side*lerp(.135,outer,u), y, z


def _foredeck(m,p):
    # The forebeam supports two separate laced trampolines. No opaque face spans the mesh.
    rings = []
    for x in samples(-2.70,2.70,.30):
        arch = .046*(1-(x/2.70)**2)
        z = -7.23+.083*abs(x/2.70)
        rings.append([(x,1.58+arch+.095*cos(t),z+.146*sin(t)) for t in (tau*j/16 for j in range(16))])
    for lo,hi in zip(rings,rings[1:]):
        for i in range(len(lo)):
            m.quad(p["wing"],lo[i-1],lo[i],hi[i],hi[i-1])
    for i,mirror in ((0,-1),(-1,1)):
        _face(m,p["silk"],rings[i],(mirror,0,0))
    rounded_box(m,p["wing"],(0,1.533,-6.23),(.229,.144,2.25),.049)
    _slab(m,p["edge"],(0,1.613,-6.16),(.169,.026,1.98),.056,.009)
    for side in (-1,1):
        def net(u,v):
            return _net_at(side,u,v)
        borders = [([net(0,v) for v in samples(0,1,.14)],(-side*.087,0,0)),
                   ([net(1,v) for v in samples(0,1,.10)],(side*.078,.009,0)),
                   ([net(u,1) for u in samples(0,1,.14)],(0,.01,.097)),
                   ([net(u,0) for u in samples(0,1,.14)],(0,.014,-.085))]
        for edge,lap in borders:
            tube(m,p["cove"],edge,.022,8)
            for a,b in zip(edge,edge[1:]):
                mid = add(mul(add(a,b),.5),lap)
                tube(m,p["net"],[a,mid,b],.009,6)
        for slope in (-1,1):
            for offset in range(-8,17):
                c = offset/8
                hits = []
                for u,v in ((0,c),(1,slope+c),(-c/slope,0),((1-c)/slope,1)):
                    if 0 <= u <= 1 and 0 <= v <= 1 and (u,v) not in hits:
                        hits.append((u,v))
                if len(hits) != 2:
                    continue
                (a,b),(d,e) = hits
                step = .27/max(abs(d-a),abs(e-b))
                points = [net(lerp(a,d,t),lerp(b,e,t)) for t in samples(0,1,step)]
                tube(m,p["net"],[add(pt,(0,.005*slope,0)) for pt in points],.012,6)
    # Recessed bullnose roller and asymmetric flukes on the central anchor bow.
    for x in (-.115,.115):
        _across(m,p["silk"],[(-7.71,1.54),(-7.67,1.65),(-7.22,1.66),(-7.09,1.58),
                              (-7.12,1.50),(-7.60,1.48)],x-.018,x+.018)
    tube(m,p["rubber"],[(-.107,1.556,-7.65),(.107,1.556,-7.65)],.044,14)
    tube(m,p["silk"],[(0,1.65,-7.14),(0,1.56,-7.63),(0,1.19,-7.83)],.032,12)
    for side in (-1,1):
        corners = [(0,1.20,-7.82),(side*.23,1.25,-7.56),(side*.285,1.20,-7.46),
                   (side*.082,1.088,-7.86),(0,1.06,-7.96)]
        for h in (0,-.013):
            _face(m,p["silk"],[add(a,(0,h,0)) for a in corners],(0,1 if not h else -1,0))
    # Two recliners on the solid forward apron, facing the water over the mesh.
    for side in (-1,1):
        x = side*1.04
        _slab(m,p["wing"],(x,1.578,-4.333),(1.38,.158,1.54),.185,.047)
        _slab(m,p["linen"],(x,1.697,-4.515),(1.28,.154,1.09),.134,.043,piping=p["flax"])
        _slab(m,p["sage"],(x,1.825,-3.882),(1.28,.158,.51),.111,.044,pitch=.36,piping=p["flax"])


def _cleat(m,p,x,y,z):
    _slab(m,p["silk"],(x,y+.016,z),(.114,.032,.301),.037,.008)
    for dz in (-.070,.070):
        tube(m,p["silk"],[(x,y+.024,z+dz),(x,y+.096,z+dz*1.19)],.026,10)
    tube(m,p["silk"],[(x,y+.129,z-.190),(x,y+.110,z-.133),(x,y+.103,z),
                       (x,y+.110,z+.133),(x,y+.129,z+.190)],.025,10)


def _handrails(m,p):
    for s in (-1,1):
        def stanchion(z,h):
            xs = _skin(s,s,z,1)[0]-s*.102
            return xs+s*.034*h, lines(z)[2]+h, z
        # A continuous fore pulpit flares around the bow; the quarter gate aft
        # has its own grips so swimmers can board between the twin handrails.
        posts = (-7.39,-6.38,-5.22,-3.79,-2.36,-.91,.54,1.99,3.43,4.52)
        for h,r,mat in ((.805,.027,"silk"),(.515,.011,"silk"),(.266,.010,"silk")):
            path = [(s*2.35,1.75+h,-6.89),(s*2.46,1.69+h,-7.31),
                    (s*2.65,1.65+h,-7.57),(s*2.79,1.65+h,-7.59)]
            path.extend(stanchion(z,h) for z in divisions(posts,.71))
            tube(m,p[mat],path,r,10 if h>.6 else 7)
        for z in posts:
            base = stanchion(z,0)
            m.cyl(p["silk"],add(base,(0,.014,0)),.064,.028,12)
            tube(m,p["silk"],[stanchion(z,.018),stanchion(z,.805)],.023,10)
        tube(m,p["silk"],[(s*2.35,lines(-6.87)[2],-6.87),(s*2.36,2.11,-6.86),
                           (s*2.35,2.47,-6.89)],.025,10)
        for z in (-6.77,-.18,4.63):
            xs = _skin(s,s,z,1)[0]-s*.28
            _cleat(m,p,xs,lines(z)[2],z)
        # The laid walk continues across the flush engine hatch. Its perimeter
        # gasket, hinges and folding ring pick out the removable panel.
        hatch = [(s*2.749+a,SOLE+.003,3.713+b) for a,b in _rect(.812,1.179,.093)]
        tube(m,p["rubber"],hatch,.010,6,True)
        for zz in (3.40,4.00):
            xx = s*3.148
            m.box(p["silk"],(xx,SOLE+.010,zz),(.075,.019,.106))
            tube(m,p["silk"],[(xx,SOLE+.018,zz-.056),(xx,SOLE+.018,zz+.056)],.012,8)
        xx = s*2.427
        m.cyl(p["silk"],(xx,SOLE+.006,3.724),.038,.010,16)
        tube(m,p["frame"],[(xx+a,SOLE+.013,3.724+b) for a,b in _rect(.043,.047,.015,2)],.004,6,True)
        # Solid boarding cheeks and a handrail follow the rake of each quarter.
        x = s*3.437
        shape = [(2.63,1.50),(4.57,1.48),(6.92,.59),(7.22,.58),(7.18,.74),
                 (6.88,.93),(4.79,2.03),(4.50,2.12),(3.61,2.11),(2.80,1.75)]
        _across(m,p["salt"],shape,x-.062,x+.062)
        tube(m,p["lagoon"],[(x+s*.065,1.73,2.85),(x+s*.065,2.06,3.64),(x+s*.065,2.07,4.48),
                            (x+s*.065,1.99,4.78),(x+s*.065,.85,6.99)],.025,8)
        trail = [(x,2.12,4.39),(x,2.32,4.51),(x,2.38,4.59),(x,2.35,4.69),
                 (x,1.10,7.05),(x,.98,7.17),(x,.80,7.18)]
        tube(m,p["silk"],trail,.028,12)
        for z,h in ((5.30,1.86),(6.38,1.295)):
            tube(m,p["silk"],[(x,h-.15,z),(x,h+.165,z)],.018,9)
        # Fixed fore roof grab and navigation lamps on deck-edge pedestals.
        x = s*3.26
        _slab(m,p["wing"],(x,1.609,-4.62),(.16,.19,.355),.063,.043)
        _slab(m,p["frame"],(x,1.719,-4.62),(.172,.069,.262),.068,.022)
        ellipsoid(m,p["green" if s>0 else "red"],(x+s*.047,1.751,-4.665),(.068,.043,.095),16,8)
    # Telescoping ladder and two upper grab loops on the starboard swim step.
    for x in (2.43,2.86):
        path = [(x,.440,7.75),(x,.746,7.81),(x,.803,7.88),(x,.805,7.99),(x,.746,8.06),
                (x,.409,8.13),(x,-.32,8.29)]
        tube(m,p["silk"],path,.027,12)
        m.cyl(p["silk"],(x,.452,7.75),.057,.029,14)
    for i in range(4):
        y = .323-i*.193
        z = 8.15+i*.042
        tube(m,p["silk"],[(2.43,y,z),(2.86,y,z)],.024,12)
        rounded_box(m,p["rubber"],(2.645,y+.004,z),(.345,.035,.075),.012)


def _wind(x,t):
    fraction = abs(x)/2.38
    return x*(1-.027*t), lerp(2.107,3.767,t), -3.60+.735*fraction**2.5+t*(.635-.077*fraction)


def _house(m,p):
    ws = samples(-2.38,2.38,.19)
    for x0,x1 in zip(ws,ws[1:]):
        a = _wind(x0,0)
        b = _wind(x1,0)
        for delta,mat,direction in ((0,"wing",-1),(.104,"wood",1)):
            pts = [(a[0],SOLE,a[2]+delta),(b[0],SOLE,b[2]+delta),
                   (b[0],b[1],b[2]+delta),(a[0],a[1],a[2]+delta)]
            _face(m,p[mat],pts,(0,0,direction))
        _face(m,p["frame"],[a,b,add(b,(0,0,.104)),add(a,(0,0,.104))],(0,1,0))
        _face(m,p["glaze"],[a,b,_wind(x1,1),_wind(x0,1)],(0,.3,-1))
    for t in (0,1):
        tube(m,p["frame"],[_wind(x,t) for x in ws],.043,12)
    for x in (-2.38,-1.24,0,1.24,2.38):
        a,b = _wind(x,0),_wind(x,1)
        size = .066 if abs(x)==2.38 else .031
        tube(m,p["frame"],[a,b],size+.012,12)
        if abs(x)==2.38:
            tube(m,p["wing"],[add(a,(0,-.07,0)),add(b,(0,.047,-.045))],size,12)
    # Two parallel-motion wipers have separate pivots, a link and a rubber blade.
    for x in (-.58,.65):
        for u, t in ((x,0),(x+.063,.014)):
            points = [add(_wind(u,.045),(0,0,-.044)),add(_wind(x+.29+t,.504),(0,0,-.060))]
            tube(m,p["frame"],points,.015,8)
        tube(m,p["rubber"],[add(_wind(x-.06,.383),(0,0,-.068)),add(_wind(x+.73,.652),(0,0,-.073))],.020,9)
    for s in (-1,1):
        x = s*2.38
        def at(z,t):
            return (x*(1-.027*t),lerp(2.107,3.767,t),z)
        front0,front1 = _wind(x,0)[2],_wind(x,1)[2]
        # Fixed forward side lights, a full-height sliding leaf parked ahead of
        # the clear 1.18 m doorway, and the short fixed light over the aft galley.
        _across(m,p["wing"],[(front0,SOLE),(-1.43,SOLE),(-1.43,2.107),(front0,2.107)],
                x-.046,x+.046)
        _face(m,p["glaze"],[at(front0,0),at(-1.43,0),at(-1.43,1),at(front1,1)],(s,0,0))
        tube(m,p["frame"],[at(front0,0),at(-1.43,0)],.037,10)
        tube(m,p["frame"],[at(-1.43,0),at(-1.43,1)],.038,10)
        for z in (-1.43,-.14):
            tube(m,p["frame"],[(x+s*.054,SOLE+.060,z),(x+s*.054,3.721,z)],.037,12)
        for y in (SOLE+.071,2.19,3.699):
            m.box(p["frame"],(x+s*.054,y,-.785),(.065,.065,1.29))
        leaf = [(x+s*.052,SOLE+.084,-1.403),(x+s*.052,SOLE+.084,-.175),
                (x+s*.052,3.679,-.175),(x+s*.052,3.679,-1.403)]
        _face(m,p["glaze"],leaf,(s,0,0))
        for inside in (-1,1):
            xp = x+s*.054+inside*.043
            tube(m,p["silk"],[(xp,2.36,-.225),(xp+inside*.058,2.395,-.225),
                                (xp+inside*.058,2.64,-.225),(xp,2.675,-.225)],.016,10)
        for z in (-.105,1.12):
            m.beam(p["frame"],(x,SOLE,z),(x-s*.061,3.78,z),.075,.082)
        for dz in (-.024,.024):
            m.box(p["silk"],(x+dz,SOLE+.011,-.145),(.019,.020,2.62))
        m.box(p["frame"],(x-s*.034,3.735,.41),(.088,.099,3.96))
        _across(m,p["wing"],[(1.12,SOLE),(2.44,SOLE),(2.44,2.18),(1.12,2.18)],x-.042,x+.042)
        _face(m,p["glaze"],[at(1.12,.044),at(2.44,.044),at(2.26,1),at(1.12,1)],(s,0,0))
        tube(m,p["frame"],[at(1.12,.044),at(2.44,.044)],.038,10)
        m.beam(p["frame"],(x,SOLE,2.44),at(2.26,1),.111,.10)
        tube(m,p["edge"],[(x-s*.038,2.19,1.12),(x-s*.038,2.19,2.44)],.028,9)


def _roof_height(x,z):
    return 3.787+.063*(1-(x/2.85)**2)-.024*smooth(1.8,5.25,z)


def _roof_outline():
    # Starboard half of the plan-view sheer; reflected only after the curved ends.
    spans = [
        ((0,-3.84),(1.12,-3.82),(2.09,-3.67),(2.47,-3.39)),
        ((2.47,-3.39),(2.74,-3.17),(2.83,-2.82),(2.84,-2.23)),
        ((2.84,-2.23),(2.88,-.11),(2.82,3.23),(2.70,4.70)),
        ((2.70,4.70),(2.66,5.02),(2.50,5.16),(2.18,5.18)),
        ((2.18,5.18),(1.52,5.24),(.64,5.27),(0,5.27)),
    ]
    half = []
    for a,b,c,d in spans:
        for t in samples(0,1,.17)[:-1]:
            u = 1-t
            half.append(tuple(u**3*a[i]+3*u*u*t*b[i]+3*u*t*t*c[i]+t**3*d[i] for i in (0,1)))
    half.append(spans[-1][-1])
    return half+[(-x,z) for x,z in reversed(half[1:-1])]


def _aft_fins(m,p):
    outer = [(4.02,1.50),(4.62,1.50),(4.61,1.97),(4.36,3.65),(4.26,3.81),
             (3.17,3.81),(3.22,3.61),(3.97,1.96)]
    inner = [(4.225,1.90),(4.39,1.90),(4.395,2.06),(4.188,3.43),(4.103,3.515),
             (3.62,3.515),(3.695,3.354),(4.175,2.04)]
    for s in (-1,1):
        center = s*2.24
        for face_side in (-1,1):
            x = center+face_side*.083
            for i in range(len(outer)):
                a,b,c,d = outer[i-1],outer[i],inner[i],inner[i-1]
                _face(m,p["wing"],[(x,y,z) for z,y in (a,b,c,d)],(face_side,0,0))
        for loop,mat,hole in ((outer,"salt",False),(inner,"lagoon",True)):
            for a,b in zip(loop,loop[1:]+loop[:1]):
                z,y = (a[0]+b[0])/2,(a[1]+b[1])/2
                outward = (0,y-2.67,z-4.09)
                if hole:
                    outward = mul(outward,-1)
                _face(m,p[mat],[(x,h,k) for x,(k,h) in ((center-.083,a),(center+.083,a),
                                                          (center+.083,b),(center-.083,b))],outward)
        _slab(m,p["silk"],(center,1.523,4.31),(.237,.049,.705),.079,.012)
        tube(m,p["edge"],[(center-s*.086,2.005,4.195),(center-s*.086,2.18,4.15),
                           (center-s*.086,3.335,3.64)],.025,10)


def _roof(m,p):
    outline = _roof_outline()
    def ring(scale,lift):
        xzs = [(x*scale,.69+(z-.69)*scale) for x,z in outline]
        return [(x,_roof_height(x,z)+lift,z) for x,z in xzs]
    profile = ((.976,0),(.991,.013),(1,.045),(1,.077),(.998,.104),(.988,.139),(.968,.162))
    rings = [ring(scale,h) for scale,h in profile]
    for low,high,mat in zip(rings,rings[1:],("wing","wing","cove","lagoon","salt","wing")):
        for i in range(len(low)):
            _face(m,p[mat],(low[i-1],high[i-1],high[i],low[i]),(low[i][0],0,low[i][2]-.69))
    for base,direction,lift,mat in ((rings[0],-1,0,"wing"),(rings[-1],1,.162,"salt")):
        # Concentric strips preserve the camber above the center aisle.
        for scale in (.72,.43,.16):
            inner = ring(scale,lift)
            for i in range(len(inner)):
                _face(m,p[mat],(base[i-1],inner[i-1],inner[i],base[i]),(0,direction,0))
            base = inner
        center = (0,_roof_height(0,.69)+lift,.69)
        for i in range(len(base)):
            _face(m,p[mat],(base[i-1],base[i],center),(0,direction,0))
    # Ceiling ribs land directly on the windshield, jambs and forked quarter frames.
    for z in (-2.30,-.10,1.13,3.70):
        tube(m,p["wing"],[(x,_roof_height(x,z)+.004,z) for x in samples(-2.36,2.36,.41)],.058,10)
    for s in (-1,1):
        for z in (-2.00,-.88,1.50,2.67,4.08):
            x = s*1.69
            y = _roof_height(x,z)-.014
            m.cyl(p["silk"],(x,y,z),.075,.026,16)
            m.cyl(p["light"],(x,y-.017,z),.052,.014,16)
        tube(m,p["edge"],[(s*2.01,_roof_height(s*2.01,z)-.019,z) for z in (-2.46,-.8,1.30,3.61)],.027,10)
    _aft_fins(m,p)
    for x in (-1.17,1.17):
        for row in range(5):
            _solar(m,p,x,-2.37+row*1.51)
    # A compact GNSS patch and cowl tuck between the front modules and the lip.
    m.cyl(p["frame"],(0,4.032,-3.35),.146,.053,24)
    ellipsoid(m,p["wing"],(0,4.071,-3.35),(.138,.067,.138),24,9)


def _solar(m,p,x,z):
    y = _roof_height(x,z)+.227
    w,length = 2.13,1.365
    for a in (-.81,.81):
        m.box(p["frame"],(x+a,y-.044,z),(.062,.076,1.11))
    _slab(m,p["solar"],(x,y,z),(w,.051,length),.049,.011)
    corners = _rect(w-.038,length-.038,.036,3)
    tube(m,p["frame"],[(x+a,y+.028,z+b) for a,b in corners],.020,8,True)
    for col in range(4):
        for row in range(3):
            cx,cz = x+(col-1.5)*.505,z+(row-1)*.422
            cw,cl,cut = .486,.398,.039
            octagon = [(-cw/2+cut,-cl/2),(cw/2-cut,-cl/2),(cw/2,-cl/2+cut),(cw/2,cl/2-cut),
                       (cw/2-cut,cl/2),(-cw/2+cut,cl/2),(-cw/2,cl/2-cut),(-cw/2,-cl/2+cut)]
            _face(m,p["cell" if (col+row)%3 else "cell2"],
                  [(cx+a,y+.029,cz+b) for a,b in octagon],(0,1,0))
    _face(m,p["solar_glass"],[(x+a,y+.044,z+b) for a,b in _rect(w-.065,length-.065,.031,3)],(0,1,0))


def _bench(m,p,x,z,width,seats,angle,cover="linen"):
    def at(u,y,v):
        dx,dz = _turn(u,v,angle)
        return x+dx,y,z+dz
    _slab(m,p["frame"],at(0,1.582,.016),(width-.14,.155,.586),.099,.028,angle)
    _slab(m,p["wood"],at(0,1.755,.006),(width,.255,.762),.129,.032,angle)
    _slab(m,p["wing"],at(0,2.035,.312),(width,.734,.151),.072,.040,angle)
    segment = (width-.038)/seats
    for i in range(seats):
        u = (i+.5-seats/2)*segment
        _slab(m,p[cover],at(u,1.943,-.029),(segment-.017,.167,.667),.095,.049,angle,p["flax"])
        _slab(m,p[cover],at(u,2.171,.247),(segment-.022,.429,.173),.080,.074,angle,p["flax"])
    tube(m,p["silk"],[at(-width*.39,1.692,-.374),at(width*.39,1.692,-.374)],.013,8)


def _pillow(m,p,mat,center,angle,roll):
    """A stitched throw pillow with a convex face, turned corners and a corded welt."""
    rows = []
    for scale,depth in ((.33,-.111),(.74,-.092),(.92,-.053),(1,0),(.92,.053),(.74,.084),(.33,.096)):
        row = []
        for i in range(24):
            c,s = cos(tau*i/24),sin(tau*i/24)
            u = .251*scale*(1 if c>=0 else -1)*abs(c)**.63
            v = .216*scale*(1 if s>=0 else -1)*abs(s)**.63
            u,v = u*cos(roll)-v*sin(roll),v*cos(roll)+u*sin(roll)
            dx,dz = _turn(u,depth+.26*v,angle)
            row.append(add(center,(dx,v,dz)))
        rows.append(row)
    for lo,hi in zip(rows,rows[1:]):
        for j in range(len(lo)):
            outward = sub(mul(add(lo[j-1],hi[j]),.5),center)
            _face(m,p[mat],(lo[j-1],lo[j],hi[j],hi[j-1]),outward)
    for row in (rows[0],rows[-1]):
        hub = mul(tuple(sum(pt[j] for pt in row) for j in range(3)),1/len(row))
        for j in range(len(row)):
            _face(m,p[mat],(row[j-1],row[j],hub),sub(hub,center))
    tube(m,p["flax"],rows[3],.005,6,True)


def _mug(m,p,x,y,z):
    # Open cup with a visible inner glaze and a free-standing loop handle.
    rings = []
    for r,h in ((.032,0),(.040,.012),(.047,.088),(.046,.098),(.040,.098),(.035,.021)):
        rings.append([(x+r*cos(a),y+h,z+r*sin(a)) for a in (tau*j/16 for j in range(16))])
    for k,(lo,hi) in enumerate(zip(rings,rings[1:])):
        for i in range(len(lo)):
            face = (lo[i-1],hi[i-1],hi[i],lo[i])
            if k < 4:
                _face(m,p["wing"],face,(lo[i][0]-x,1 if k==3 else 0,lo[i][2]-z))
            else:
                _face(m,p["wing"],face,(x-lo[i][0],0,z-lo[i][2]))
    _face(m,p["wood"],rings[-1],(0,1,0))
    tube(m,p["wing"],[(x+.043,y+.076,z),(x+.065,y+.081,z),(x+.074,y+.070,z),
                       (x+.071,y+.047,z),(x+.053,y+.033,z),(x+.040,y+.035,z)],.008,8)


def _table(m,p,x,z,w,length):
    for dz in (-length*.245,length*.245):
        _slab(m,p["silk"],(x,1.524,z+dz),(.283,.044,.252),.093,.012)
        m.cyl(p["silk"],(x,1.819,z+dz),.050,.565,18)
        m.cyl(p["frame"],(x,2.102,z+dz),.087,.058,18)
    _slab(m,p["frame"],(x,2.132,z),(w-.057,.051,length-.055),.148,.015)
    _slab(m,p["wood"],(x,2.177,z),(w,.066,length),.165,.019)
    for dz in (-length*.204,length*.204):
        m.box(p["edge"],(x,2.211,z+dz),(w-.09,.003,.008))


def _lounge(m,p):
    # Forward dining banquette and an independently supported aft settee.
    _bench(m,p,-1.892,-1.382,2.10,3,-pi/2)
    _bench(m,p,-1.081,-2.461,1.287,2,pi)
    _pillow(m,p,"sage",(-2.024,2.188,-1.995),-pi/2,-.18)
    _pillow(m,p,"clay",(-1.156,2.207,-2.576),pi,.15)
    _table(m,p,-.858,-1.266,.855,1.411)
    _slab(m,p["lagoon"],(-.86,2.226,-1.28),(.384,.028,.59),.075,.010,.08)
    _mug(m,p,-.908,2.242,-1.458)
    m.cyl(p["flax"],(-.834,2.253,-1.195),.115,.019,22)
    _mug(m,p,-.842,2.267,-1.193)
    _bench(m,p,-.949,4.213,2.151,3,0,"linen")
    _bench(m,p,-1.909,3.126,1.352,2,-pi/2,"sage")
    # Fender lockers open from the quarter, through the outside of the settee.
    for xx in (-1.462,-.438):
        rounded_box(m,p["frame"],(xx,2.032,4.608),(.946,.414,.022),.010)
        rounded_box(m,p["salt"],(xx,2.032,4.622),(.925,.391,.024),.011)
        tube(m,p["silk"],[(xx,2.153,4.632),(xx,2.153,4.647)],.035,16)
        m.box(p["frame"],(xx,2.154,4.647),(.042,.012,.008))
    tube(m,p["edge"],[(-1.90,2.335,4.605),(-.95,2.335,4.605),(.001,2.335,4.605)],.018,9)
    _pillow(m,p,"clay",(-1.629,2.193,4.306),0,.19)
    _pillow(m,p,"sage",(-.369,2.177,4.316),0,-.17)
    _table(m,p,-.885,3.172,.777,1.006)
    # A buckled cruising atlas and a turned cup on the aft table.
    _slab(m,p["cove"],(-.939,2.231,3.067),(.232,.038,.313),.019,.009,-.15)
    _slab(m,p["linen"],(-.940,2.251,3.067),(.213,.006,.292),.014,.002,-.15)
    _slab(m,p["lagoon"],(-.940,2.259,3.067),(.228,.008,.308),.016,.002,-.15)
    _mug(m,p,-.866,2.211,3.408)


def _galley(m,p):
    x,z = 1.942,1.90
    w,length = .779,1.902
    counter_y = 2.393
    sink_x,sink_z = x,1.518
    outside = [(x+a,z+b) for a,b in _rect(w,length,.094)]
    hole = [(sink_x+a,sink_z+b) for a,b in _rect(.416,.539,.066)]
    floor = [(sink_x+a,sink_z+b) for a,b in _rect(.332,.455,.061)]
    m.box(p["frame"],(x,1.556,z),(w-.132,.109,length-.135))
    m.box(p["wood"],(x+w/2-.040,1.978,z),(.078,.773,length-.042))
    for d in (-1,1):
        m.box(p["wood"],(x,1.978,z+d*(length/2-.047)),(w-.04,.773,.072))
    # Cabinet doors are separate from the worktop so the sink has a real basin.
    for off in (-.58,0,.58):
        rounded_box(m,p["wood"],(x-w/2+.033,1.973,z+off),(.068,.718,.555),.018)
        xp = x-w/2-.003
        tube(m,p["bronze"],[(xp,2.206,z+off-.084),(xp-.036,2.206,z+off-.084),
                             (xp-.036,2.206,z+off+.084),(xp,2.206,z+off+.084)],.011,8)
    def ring(poly,h):
        return [(a,h,b) for a,b in poly]
    top,lip = ring(outside,counter_y),ring(hole,counter_y)
    bottom = ring(outside,counter_y-.049)
    well = ring(floor,counter_y-.151)
    for i in range(len(top)):
        _face(m,p["wing"],(top[i-1],top[i],lip[i],lip[i-1]),(0,1,0))
        _face(m,p["wing"],(top[i-1],bottom[i-1],bottom[i],top[i]),(top[i][0]-x,0,top[i][2]-z))
        _face(m,p["silk"],(lip[i-1],lip[i],well[i],well[i-1]),(sink_x-well[i][0],.1,sink_z-well[i][2]))
    _face(m,p["silk"],well,(0,1,0))
    tube(m,p["silk"],lip,.010,9,True)
    m.cyl(p["frame"],(sink_x,counter_y-.147,sink_z),.033,.007,16)
    # Swan neck, mixer lever and induction glass sit on opposing halves.
    fx,fz = x+.302,sink_z-.008
    m.cyl(p["silk"],(fx,counter_y+.020,fz),.040,.041,16)
    tube(m,p["silk"],[(fx,counter_y+.039,fz),(fx,counter_y+.236,fz),(fx-.020,counter_y+.298,fz),
                       (fx-.067,counter_y+.330,fz),(fx-.159,counter_y+.330,fz),
                       (fx-.203,counter_y+.306,fz),(fx-.213,counter_y+.256,fz)],.018,12)
    tube(m,p["silk"],[(fx,counter_y+.085,fz),(fx,counter_y+.122,fz-.077)],.009,9)
    _slab(m,p["solar"],(x,2.409,2.33),(.508,.029,.706),.045,.009)
    for dz,r in ((-.168,.116),(.154,.132)):
        tube(m,p["frame"],[(x+r*cos(tau*j/24),2.425,2.33+dz+r*sin(tau*j/24)) for j in range(24)],.006,6,True)
    # The window shelf has raised fiddles and through-bolted end brackets.
    for zz in (1.39,2.25):
        m.beam(p["silk"],(2.335,2.554,zz),(2.195,2.711,zz),.027,.041)
    _slab(m,p["wood"],(2.231,2.733,1.838),(.222,.043,1.083),.039,.014)
    tube(m,p["silk"],[(2.129,2.75,1.317),(2.129,2.806,1.346),(2.129,2.806,2.328),
                       (2.129,2.75,2.36)],.011,8)
    for zz in (1.50,1.67):
        _mug(m,p,2.241,2.755,zz)
    for zz,h in ((2.024,.121),(2.177,.149)):
        m.cyl(p["sage"],(2.234,2.755+h/2,zz),.052,h,16)
        m.cyl(p["wood"],(2.234,2.761+h,zz),.055,.019,16)


def _helm(m,p):
    # A folding-footrest helm chair and an inclined dual-display binnacle.
    x = 1.238
    flanks = [(-2.82,SOLE),(-2.13,SOLE),(-2.02,1.74),(-2.08,2.25),(-2.67,2.551),(-2.87,2.452)]
    recess = [(-2.0379,1.892),(-2.266,1.892),(-2.266,2.092),(-2.0614,2.092)]
    _across(m,p["wing"],flanks,x-.751,x-.421)
    _across(m,p["wing"],flanks[:3]+recess+flanks[3:],x-.421,x+.386)
    _across(m,p["wing"],flanks,x+.386,x+.751)
    m.box(p["frame"],(x-.017,1.992,-2.262),(.803,.194,.013))
    m.box(p["wood"],(x-.017,1.906,-2.143),(.803,.026,.214))
    tube(m,p["silk"],[(x-.413,1.950,-2.054),(x+.378,1.950,-2.054)],.012,9)
    _across(m,p["rubber"],[(-2.722,2.553),(-2.655,2.572),(-2.059,2.267),(-2.066,2.225),
                            (-2.116,2.222),(-2.72,2.502)],x-.775,x+.775)
    def dash(u,v,offset=.003):
        return u, 2.570-(v+2.655)*.512+offset, v
    for display,cx in enumerate((x-.410,x+.161)):
        width,depth = (.505,.329) if display==0 else (.476,.329)
        cz = -2.411
        for delta,mat,height in ((0,"frame",.009),(.021,"chart",.014)):
            points = [dash(cx+a,cz+b,height) for a,b in _rect(width-2*delta,depth-2*delta,.022,3)]
            _face(m,p[mat],points,(0,1,.5))
        def display_line(points,material,radius):
            tube(m,p[material],[dash(cx+a,cz+b,.021) for a,b in points],radius,6)
        if display==0:
            coast = [(-.233,-.141),(-.158,-.141),(-.118,-.100),(-.145,-.067),
                     (-.114,-.042),(-.145,-.022),(-.182,.082),(-.233,.108)]
            outline,cap = polygon(coast)
            for a,b,c in cap:
                _face(m,p["sage"],[dash(cx+outline[i][0],cz+outline[i][1],.019) for i in (a,b,c)],(0,1,.5))
            display_line([(-.085,.137),(-.047,.063),(.005,.046),(.043,-.027),(.11,-.065)],"light",.005)
            display_line([(-.040,-.100),(.048,-.113),(.094,-.093),(.140,-.087)],"dial",.003)
        else:
            for off in (-.104,.097):
                display_line([(off+.074*cos(t),.012+.085*sin(t)) for t in samples(pi*.78,pi*2.22,.19)],"dial",.005)
                display_line([(off,.012),(off+.036,-.035)],"light",.006)
                display_line([(off-.043,.106),(off+.041,.106)],"dial",.004)
    for i in range(4):
        u = x-.56+i*.112
        tube(m,p["silk"],[dash(u,-2.180,.014),dash(u+.056,-2.180,.014)],.009,8)
    # Wheel cant is resolved in its own orthogonal plane, including the dish in the spokes.
    hub = (x-.129,2.386,-1.906)
    up = unit((0,.857,-.516))
    axis = unit((0,.516,.857))
    def around(r,t,axial=0):
        return add(hub,add((r*cos(t),0,0),add(mul(up,r*sin(t)),mul(axis,axial))))
    tube(m,p["frame"],[add(hub,mul(axis,-.255)),hub],.090,16)
    tube(m,p["cove"],[around(.208,tau*i/32,.049) for i in range(32)],.023,12,True)
    for a in (-pi/2,pi/6,5*pi/6):
        for delta in (-.087,.087):
            tube(m,p["silk"],[around(.045,a+delta,0),around(.128,a+delta,.024),
                               around(.190,a+delta,.047)],.011,9)
    tube(m,p["silk"],[add(hub,mul(axis,-.013)),add(hub,mul(axis,.038))],.059,20)
    tube(m,p["bronze"],[add(hub,mul(axis,.037)),add(hub,mul(axis,.044))],.034,16)
    for i in range(2):
        xx = x+.553+i*.092
        _slab(m,p["frame"],(xx,2.347,-2.212),(.075,.035,.224),.030,.010)
        tube(m,p["silk"],[(xx,2.351,-2.216),(xx,2.421,-2.230),(xx,2.487,-2.195)],.015,10)
        ellipsoid(m,p["rubber"],(xx,2.491,-2.176),(.031,.029,.058),16,8)
    _slab(m,p["silk"],(x,1.523,-1.068),(.487,.043,.517),.13,.013)
    m.cyl(p["silk"],(x,1.711,-1.068),.089,.338,20)
    m.cyl(p["frame"],(x,1.849,-1.068),.135,.098,20)
    _slab(m,p["clay"],(x,1.975,-1.105),(.716,.196,.661),.121,.060,piping=p["flax"])
    _slab(m,p["wing"],(x,2.210,-.820),(.723,.622,.157),.075,.048)
    _slab(m,p["clay"],(x,2.267,-.872),(.655,.509,.150),.072,.047,piping=p["flax"])
    for s in (-1,1):
        xx = x+s*.358
        tube(m,p["silk"],[(xx,1.955,-.861),(xx,2.128,-.925),(xx,2.128,-1.274)],.023,10)
        rounded_box(m,p["clay"],(xx,2.167,-1.096),(.093,.069,.407),.028)
    tube(m,p["silk"],[(x-.24,1.79,-1.19),(x-.24,1.703,-1.52),(x+.24,1.703,-1.52),
                       (x+.24,1.79,-1.19)],.021,10)
    rounded_box(m,p["rubber"],(x,1.712,-1.503),(.505,.041,.117),.015)


def _collisions():
    boxes = []
    def box(x,bottom,top,z,w,length,yaw=0):
        boxes.append(((x,(bottom+top)/2,z),(w,top-bottom,length),yaw))
    for s in (-1,1):
        # A narrower immersed body under each cap preserves the entire center tunnel.
        spans = (-8.09,-7.76,-7.21,-6.57,-5.70,-4.58,-3.81,-1.30,1.70,4.58)
        for a,b in zip(spans,spans[1:]):
            z = (a+b)/2
            x,r,h,keel = lines(z)
            width = 2*r*.96
            box(s*x,keel*.87,.244,z,width*.72,b-a+.005)
            box(s*x,.24,h,z,width,b-a+.005)
        for a,b,top in STEPS:
            z = (a+b)/2
            x,r,_,keel = lines(z)
            box(s*x,keel*.85,top,z,2*r*.96,b-a+.004)
        half = 1/6
        for v in (half,.5,1-half):
            for u in (half,.5,1-half):
                pos = _net_at(s,u,v)
                w = abs(_net_at(s,min(1,u+half),v)[0]-_net_at(s,max(0,u-half),v)[0])
                length = _net_at(s,u,v+half)[2]-_net_at(s,u,v-half)[2]
                box(pos[0],pos[1]-.041,pos[1],pos[2],w,length)
        # Rail envelope is confined to the solid outer cheek; both stairs remain open.
        box(s*3.437,SOLE,2.05,4.02,.121,1.08)
        box(s*2.38,SOLE,3.73,-1.53,.08,2.77)
        box(s*2.37,SOLE,3.73,1.78,.082,1.28)
        box(s*2.24,SOLE,3.69,4.25,.167,.35)
        box(s*1.04,SOLE,1.81,-4.33,1.30,1.45)
    for a,b in zip((DECK_FRONT,-3.81,-1.2,1.92,4.58),(-3.81,-1.2,1.92,4.58,DECK_AFT)):
        z = (a+b)/2
        # Only the thickness actually available at the crown goes into the collision.
        box(0,1.178,SOLE,z,2*_bridge_width(z)+.14,b-a+.006)
    box(0,1.49,1.615,-6.22,.23,2.23)
    box(0,1.535,1.667,-7.19,5.32,.19)
    for y0,y1 in ((SOLE,2.11),(2.11,2.66),(2.66,3.23),(3.23,3.75)):
        t = clamp(((y0+y1)/2-2.107)/(3.767-2.107))
        for a,b in zip((-2.38,-1.19,0,1.19),(-1.19,0,1.19,2.38)):
            pa,pb = _wind(a,t),_wind(b,t)
            dx,dz = pb[0]-pa[0],pb[2]-pa[2]
            box((pa[0]+pb[0])/2,y0,y1,(pa[2]+pb[2])/2,(dx*dx+dz*dz)**.5,.117,
                -atan(dz/dx)*180/pi)
    box(0,3.80,3.96,.73,5.26,8.35)
    box(1.94,SOLE,2.393,1.91,.775,1.89)
    box(1.24,SOLE,2.29,-2.44,1.49,.73)
    box(1.24,SOLE,2.44,-1.08,.67,.59)
    for x,z,w,ln in ((-1.89,-1.38,.72,2.06),(-1.08,-2.46,1.26,.70),
                     (-.95,4.21,2.12,.73),(-1.91,3.13,.73,1.31)):
        box(x,SOLE,2.02,z,w,ln)
    box(-.858,2.13,2.21,-1.266,.84,1.38)
    box(-.885,2.13,2.21,3.172,.76,.98)
    return boxes


COLLIDERS = _collisions()


def build(m):
    p = _palette(m)
    for hull in (-1,1):
        _demihull(m,p,hull)
        _propulsion(m,p,hull)
    _bridge(m,p)
    _foredeck(m,p)
    _handrails(m,p)
    _house(m,p)
    _roof(m,p)
    _lounge(m,p)
    _galley(m,p)
    _helm(m,p)
    m.sign("ISLA TWIN",(0,1.304,DECK_AFT+.008),1.02,.132,yaw=180,color="#35575a")
