"""Lucerna 68. Fairbody, deck joinery and accommodation drawn in metres.

The station numbers run aft from the stem. The design waterline is Y = 0.
The lower windows interrupt the hull skin; their frames return into the hull.
"""
from functools import lru_cache
from math import cos, pi, radians, sin, sqrt, tau

from architecture.geometry import polygon
from vehicles.geometry import Profile, add, clamp, cross, divisions, dot, lerp, mul, samples, smooth, sub, unit
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Lucerna 68"
CATEGORY = "Яхты"

# Sheer half-breadth, sheer height, chine height, chine/shear breadth and keel.
STEM, TRANSOM = -10.35, 8.06
LINES = Profile([
    (STEM, .000, 2.440,  .31, .49, -.09),
    (-9.88, .295, 2.391,  .17, .50, -.36),
    (-9.09, .717, 2.309,  .03, .57, -.63),
    (-7.68, 1.368, 2.180, -.12, .70, -.86),
    (-5.75, 2.052, 2.037, -.23, .83, -1.00),
    (-3.46, 2.535, 1.878, -.30, .917, -1.08),
    (-1.20, 2.744, 1.750, -.34, .961, -1.07),
    (1.64, 2.802, 1.679, -.30, .985, -.98),
    (4.62, 2.767, 1.655, -.21, 1.003, -.84),
    (6.73, 2.683, 1.652, -.14, 1.009, -.68),
    (TRANSOM, 2.482, 1.655, -.08, 1.025, -.54),
])
_lines = lru_cache(maxsize=8192)(LINES)
SOLE = 1.681
FLY = 3.989
PLATFORM = .476


def _materials(m):
    finishes = {
        "hull": ("Midnight lapis polyurethane", "#233f62", .205, .18),
        "bottom": ("Blue slate antifouling", "#304554", .60, .025),
        "pearl": ("Pearl ivory GRP", "#ede9dc", .29, .09),
        "inset": ("Warm porcelain mouldings", "#cec9ba", .39, .07),
        "carbon": ("Graphite enamel", "#25333b", .265, .22),
        "rubber": ("Smoked EPDM and shadow joints", "#303739", .71),
        "metal": ("Brushed duplex stainless", "#b9c5c6", .249, .79),
        "gold": ("Satin champagne alloy", "#bc9869", .315, .70),
        "prop": ("Cast nickel aluminium bronze", "#a68a57", .35, .73),
        "glass": ("Smoke blue laminated glazing", "#799caa", .115, .16, 0, .38),
        "port": ("Deep blue cabin port glass", "#45697a", .145, .26, 0, .66),
        "crystal": ("Pressed clear table glass", "#c5d7cf", .105, .055, 0, .24),
        "teak": ("Silver honey teak", "#c5a77f", .56),
        "teak2": ("Quarter-sawn teak", "#bd9e75", .55),
        "margin": ("Teak margin boards", "#aa875e", .46),
        "caulk": ("Pitched deck seams", "#66574a", .75),
        "walnut": ("Oiled walnut joinery", "#84583b", .36, .018),
        "linen": ("Parchment marine upholstery", "#e7d9bd", .64),
        "leather": ("Saddle leather upholstery", "#ba8259", .63),
        "welt": ("Flax cushion welts", "#c6aa81", .67),
        "twill": ("Muted agave woven cushions", "#607c77", .83),
        "screen": ("Navigation display phosphor", "#487e85", .19, .09, .24),
        "warm": ("Opal warm deck lenses", "#ffd591", .215, .035, .92),
        "red": ("Port ruby lens", "#dc3644", .17, .10, .63),
        "green": ("Starboard emerald lens", "#43b66d", .17, .10, .64),
    }
    return {key: m.mat(*spec) for key, spec in finishes.items()}


def _face(m, mat, points, outward, normals=None):
    keep = []
    for i, point in enumerate(points):
        if not keep or dot(sub(point, points[keep[-1]]), sub(point, points[keep[-1]])) > 1e-16:
            keep.append(i)
    if len(keep) > 2 and dot(sub(points[keep[0]], points[keep[-1]]), sub(points[keep[0]], points[keep[-1]])) < 1e-16:
        keep.pop()
    if len(keep) < 3:
        return
    a, b, c = (points[i] for i in keep[:3])
    if dot(cross(sub(b, a), sub(c, a)), outward) < 0:
        keep.reverse()
    m._face(mat, [points[i] for i in keep], normals=[normals[i] for i in keep] if normals else None)


def _sheet(m, mat, rows, facing, normals=None):
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for j in range(len(a)-1):
            ns = None
            if normals:
                ns = (normals[i][j], normals[i+1][j], normals[i+1][j+1], normals[i][j+1])
            _face(m, mat, (a[j], b[j], b[j+1], a[j+1]), facing, ns)


def _fair_rows(rows,tolerance):
    """Keep enough stations for every edge of a strip to stay within tolerance."""
    if len(rows)<3:
        return rows
    kept={0,len(rows)-1}
    pairs=[(0,len(rows)-1)]
    while pairs:
        a,b=pairs.pop()
        if b<=a+1:
            continue
        spans=[sub(q,p) for p,q in zip(rows[a],rows[b])]
        inv=[1/max(dot(v,v),1.e-18) for v in spans]
        worst=tolerance*tolerance
        split=None
        for i in range(a+1,b):
            for point,origin,span,k in zip(rows[i],rows[a],spans,inv):
                delta=sub(point,origin)
                e=sub(delta,mul(span,clamp(dot(delta,span)*k)))
                error=dot(e,e)
                if error>worst:
                    worst,split=error,i
        if split is not None:
            kept.add(split)
            pairs.extend(((a,split),(split,b)))
    return [rows[i] for i in sorted(kept)]


def _rail(m, mat, points, radius, sides):
    path=[r[0] for r in _fair_rows([[p] for p in points],min(.005,radius*.21))]
    tube(m, mat, path, radius, sides)


def _across(m, mat, outline_zy, left, right):
    """Extrude a side elevation across the beam."""
    ring, triangles = polygon(outline_zy)
    lo = [(left, y, z) for z, y in ring]
    hi = [(right, y, z) for z, y in ring]
    for a, b, c in triangles:
        m.tri(mat, lo[a], lo[b], lo[c])
        m.tri(mat, hi[c], hi[b], hi[a])
    for i in range(len(ring)):
        m.quad(mat, hi[i-1], hi[i], lo[i], lo[i-1])


def _rect(width, length, radius, steps=4):
    """Clockwise viewed from above; first edge is the starboard side."""
    radius = min(width*.48, length*.48, radius)
    ring = []
    for cx, cz, angle in ((1, 1, 0), (-1, 1, pi/2), (-1, -1, pi), (1, -1, 3*pi/2)):
        for i in range(steps+1):
            t = angle + pi*i/(2*steps)
            ring.append((cx*(width/2-radius)+radius*cos(t), cz*(length/2-radius)+radius*sin(t)))
    return ring


def _panel(m,mat,center,size,radius,yaw=0):
    """Rolled panel edge on the broad face, with a much smaller arris across its thickness."""
    axis=min(range(3),key=size.__getitem__)
    h=size[axis]/2
    if 2*h>.10 and max(size)<5.4*h:
        rounded_box(m,mat,center,size,radius,yaw)
        return
    u,v=(axis+1)%3,(axis+2)%3
    edge=min(h*.68,radius*.57)
    r=min(size[u]*.42,size[v]*.42,radius)
    c,s=cos(radians(yaw)),sin(radians(yaw))
    def rotate(q):
        return q[0]*c+q[2]*s,q[1],q[2]*c-q[0]*s
    layers=[]
    all_normals=[]
    for level,inset,ny in ((-h,edge,-1.),(-h+edge,0,-.17),(h-edge,0,.17),(h,edge,1.)):
        w,l=size[u]-2*inset,size[v]-2*inset
        radius2=max(.0001,r-inset)
        row,ns=[],[]
        for a,b in _rect(w,l,radius2,2 if r>.033 else 1):
            local=[0.,0.,0.]
            local[axis],local[u],local[v]=level,a,b
            row.append(add(center,rotate(local)))
            radial=unit((a-clamp(a,-w/2+radius2,w/2-radius2),0,b-clamp(b,-l/2+radius2,l/2-radius2)))
            normal=[0.,0.,0.]
            normal[axis],normal[u],normal[v]=ny,radial[0]*sqrt(1-ny*ny),radial[2]*sqrt(1-ny*ny)
            ns.append(rotate(normal))
        layers.append(row)
        all_normals.append(ns)
    for i,(lo,hi) in enumerate(zip(layers,layers[1:])):
        for j in range(len(lo)):
            k=j-1
            normals=(all_normals[i][k],all_normals[i][j],all_normals[i+1][j],all_normals[i+1][k])
            _face(m,mat,(lo[k],lo[j],hi[j],hi[k]),add(normals[0],normals[2]),normals)
    for i in (0,-1):
        axial=[0.,0.,0.]
        axial[axis]=-h if i==0 else h
        center_cap=add(center,rotate(axial))
        for j in range(len(layers[i])):
            _face(m,mat,(layers[i][j-1],layers[i][j],center_cap),all_normals[i][j])


def _rake(z):
    a = (z-STEM)/(TRANSOM-STEM)
    return 1.49*(1-a)**6 + .236*a**7


def _skin(side, z, t, recess=0.):
    w, sheer, chine, broad, _ = _lines(z)
    flare = .016 + .048*(1-smooth(-7.2, -.5, z)) + .019*smooth(3., TRANSOM, z)
    width = w*(lerp(broad, 1., t) + flare*sin(pi*t))
    return side*(width-recess), lerp(chine, sheer, t), z+(1-t)*_rake(z)


def _bilge(side, z, f):
    w, _, chine, broad, keel = _lines(z)
    return (side*w*broad*f, lerp(keel, chine, f*(1+.19*(1-f))),
            z+_rake(z)+.39*(1-smooth(STEM, -4.7, z))*(1-f*f))


def _normal(fn, a, b, direction):
    da = sub(fn(a+.0003, b), fn(a-.0003, b))
    db = sub(fn(a, b+.0003), fn(a, b-.0003))
    n = unit(cross(da, db))
    return n if dot(n, direction) >= 0 else mul(n, -1)


def _deck(x, z):
    width, sheer, *_ = _lines(z)
    if width < .001:
        return x, sheer, z
    center = lerp(sheer+.042, SOLE, smooth(-5.83, -4.60, z))
    return x, lerp(center, sheer, smooth(.64, 1, abs(x)/width)), z


def _transom(f, t):
    x, y, z = _skin(1, TRANSOM, t)
    return x*f, y + (SOLE-_lines(TRANSOM)[1])*t*(1-f*f), z+.235*(1-f*f)*t


# The leading and trailing ends of each port are cut on a shallow diagonal.
PORTS = ((-6.69, -4.22, 2), (-3.71, 1.26, 3), (2.31, 4.25, 1))


def _lights_profile(a, b):
    return Profile([(a, .646, .686), (a+.048,.612,.705), (a+.239,.521,.733),
                    (a+.45,.505,.734), (b-.49,.510,.732), (b-.23,.515,.727),
                    (b-.062,.539,.647), (b,.566,.603)])


def _hull(m, p):
    for side in (-1, 1):
        outward = (side, 0, 0)
        side_fn = lambda z, t: _skin(side, z, t)
        bottom_fn = lambda z, f: _bilge(side, z, f)
        def band(zs, low, high, mat, count=3):
            coords = [[(z, lerp(low(z), high(z), i/count)) for i in range(count+1)] for z in zs]
            _sheet(m, p[mat], [[side_fn(z,t) for z,t in row] for row in coords], outward,
                   [[_normal(side_fn,z,t,outward) for z,t in row] for row in coords])

        def at_water(z, y):
            _, h, cy, *_ = _lines(z)
            return clamp((y+.049*(1-smooth(-8., -3.0, z))-cy)/(h-cy))

        zs = divisions([*LINES.z, *[z for a,b,n in PORTS for z in _lights_profile(a,b).z]], .34)
        for low, high, mat, number in (
                (lambda z: 0., lambda z: at_water(z,.095), "bottom", 2),
                (lambda z: at_water(z,.095), lambda z: at_water(z,.166), "pearl", 1),
                (lambda z: at_water(z,.166), lambda z: at_water(z,.183), "gold", 1)):
            band(zs, low, high, mat, number)
        last = STEM
        for a,b,panes in (*PORTS, (TRANSOM,TRANSOM,0)):
            section = [v for v in zs if last <= v <= a]
            band(section, lambda z: at_water(z,.183), lambda z: 1., "hull", 7)
            if not panes:
                break
            shape = _lights_profile(a,b)
            section = [v for v in zs if a <= v <= b]
            band(section, lambda z: at_water(z,.183), lambda z: shape(z)[0], "hull", 4)
            band(section, lambda z: shape(z)[1], lambda z: 1., "hull", 4)
            def pane(z, v, depth):
                low, high = shape(z)
                return _skin(side,z,lerp(low, high,v),depth)
            # A plated lip, a black bevel and a second glazing bed surround the pane.
            for v in (0,1):
                for d0,d1,mat in ((0,.014,"metal"),(.014,.083,"rubber")):
                    _sheet(m,p[mat],[[pane(z,v,d0),pane(z,v,d1)] for z in section],
                           (side*.2,1 if v == 0 else -1,0))
            for z, direction in ((a,1),(b,-1)):
                for d0,d1,mat in ((0,.014,"metal"),(.014,.083,"rubber")):
                    _face(m,p[mat],(pane(z,0,d0),pane(z,1,d0),pane(z,1,d1),pane(z,0,d1)),(0,0,direction))
            _sheet(m,p["port"],[[pane(z,0,.082),pane(z,1,.082)] for z in section],outward)
            for j in range(1,panes):
                z = lerp(a,b,j/panes)
                _sheet(m,p["carbon"],[[pane(z-.038+v*.11,v,.066),pane(z+.038+v*.11,v,.066)]
                                      for v in (0,.5,1)],outward)
            last = b

        bilge = [[(z,f) for f in samples(0,1,.13)] for z in divisions(LINES.z,.46)]
        facing = (side*.30,-1,0)
        _sheet(m,p["bottom"],[[bottom_fn(z,f) for z,f in row] for row in bilge],facing,
               [[_normal(bottom_fn,z,f,facing) for z,f in row] for row in bilge])

        # Integral spray rails taper away at the ends. Their folded sections catch separate highlights.
        for a,b,f,reach in ((-8.91,6.95,.976,.070),(-6.43,7.68,.632,.055)):
            rows = []
            for z in samples(a,b,.30):
                flare = smooth(a,a+.9,z)*(1-smooth(b-.72,b,z))
                x,y,zz = _bilge(side,z,f)
                rows.append([(x,y,zz),(x+side*reach*flare,y-.043*flare,zz),
                             (x+side*.013*flare,y-.065*flare,zz)])
            for j,look in ((0,(side,.4,0)),(1,(side,-1,0))):
                _sheet(m,p["bottom"],[row[j:j+2] for row in rows],look)
        _rail(m,p["rubber"],[_skin(side,z,.975) for z in zs],.025,8)
        _rail(m,p["metal"],[_skin(side,z,.976,-.016) for z in zs],.015,8)

    fs = samples(-1,1,.075)
    for lo,hi,key in ((0,.101,"bottom"),(.101,.143,"pearl"),(.143,1,"hull")):
        _sheet(m,p[key],[[_transom(f,lerp(lo,hi,k/4)) for k in range(5)] for f in fs],(0,0,1))
    _sheet(m,p["bottom"],[[_bilge(-1 if f < 0 else 1,TRANSOM,abs(f)),_transom(f,0)]
                          for f in fs],(0,0,1))
    _sheet(m,p["inset"],[[_deck(f*_lines(TRANSOM)[0], TRANSOM),_transom(f,1)] for f in fs],(0,1,0))
    tube(m,p["metal"],[_transom(f,.976) for f in fs],.018,8)


def _deck_field(m, p, zs, limits, surface, pitch=.124, margin=.115):
    """Fit straight laid teak, seams and margin boards to a variable-width deck."""
    def ribbon(low, high, mat):
        pair = [[surface(low(z),z),surface(high(z),z)] for z in zs]
        _sheet(m,p[mat],_fair_rows(pair,.00056),(0,1,0))
    def edge(z, port, offset):
        a,b = limits(z)
        return lerp(a,b,.5)-max(0,(b-a)*.5-offset) if port else lerp(a,b,.5)+max(0,(b-a)*.5-offset)
    for port in (True,False):
        for a,b,mat in ((0,.047,"pearl"),(.047,margin,"margin"),(margin,margin+.008,"caulk")):
            ribbon(lambda z:edge(z,port,a), lambda z:edge(z,port,b), mat)
    def clip(x,z):
        return clamp(x,edge(z,True,margin+.008),edge(z,False,margin+.008))
    extreme = max(max(abs(x) for x in limits(z)) for z in zs)
    count = int(extreme/pitch)+1
    for i in range(-count,count):
        x = i*pitch
        ribbon(lambda z:clip(x,z),lambda z:clip(x+.006,z),"caulk")
        ribbon(lambda z:clip(x+.006,z),lambda z:clip(x+pitch,z),"teak2" if (i*3)%7 < 2 else "teak")
        # Butt ends are staggered in four courses, landing clear of the covering boards.
        z = zs[0]+.79+(i%4)*.861
        while z < zs[-1]-.02:
            if edge(z,True,margin+.012) < x and x+pitch < edge(z,False,margin+.012):
                pts = [surface(q,r) for q,r in ((x+.006,z),(x+pitch,z),(x+pitch,z+.007),(x+.006,z+.007))]
                _face(m,p["caulk"],[(px,py+.0014,pz) for px,py,pz in pts],(0,1,0))
            z += 3.44


def _squab(m,p,x,y,z,width,length,height,tilt=0,mat="linen",piped=True):
    """Boxed marine cushion with a full edge roll and raised sewn top seam."""
    rows = []
    for inset,h in ((.030,.02),(.006,.17),(0,.48),(.009,.75),(.032,.93),(.075,1)):
        ring = _rect(width-2*inset,length-2*inset,min(.115,width*.24),3)
        rows.append([(x+a,y+height*h+tilt*(b/length+.5),z+b) for a,b in ring])
    for low,high in zip(rows,rows[1:]):
        for j in range(len(low)):
            i = j-1
            surf = (low[i],high[i],high[j],low[j])
            out = ((low[i][0]+low[j][0])*.5-x,.015,(low[i][2]+low[j][2])*.5-z)
            _face(m,p[mat],surf,out)
    top = rows[-1]
    crown = (x,y+height+tilt*.5+.011,z)
    for j in range(len(top)):
        _face(m,p[mat],(top[j-1],top[j],crown),(0,1,0))
        _face(m,p[mat],(rows[0][j],rows[0][j-1],(x,y+.002+tilt*.5,z)),(0,-1,0))
    if piped:
        tube(m,p["welt"],rows[-2],.0065,6,True)


def _cleat(m,p,x,y,z,size=.37):
    _panel(m,p["metal"],(x,y+.013,z),(.118,.026,size*.91),.010)
    for dz in (-size*.19,size*.19):
        m.cyl(p["metal"],(x,y+.055,z+dz),.028,.086,12,.037)
    tube(m,p["metal"],[(x,y+.127,z-size*.5),(x,y+.115,z-size*.31),(x,y+.107,z),
                       (x,y+.115,z+size*.31),(x,y+.127,z+size*.5)],.024,10)
    for dz in (-size*.33,size*.33):
        for dx in (-.039,.039):
            m.cyl(p["carbon"],(x+dx,y+.026,z+dz),.007,.003,8)


def _downlight(m,p,x,y,z,radius=.065):
    m.cyl(p["metal"],(x,y-.012,z),radius,.029,16)
    m.cyl(p["warm"],(x,y-.027,z),radius*.73,.010,16)


# The upper and lower window corners follow independent sheer lines. The
# pillars consequently rake progressively less towards the sliding aft doors.
HOUSE = Profile([
    (0., -5.06,1.597,2.489, -3.315,1.554,3.737),
    (.18,-3.43,1.722,2.362, -2.070,1.639,3.766),
    (.40,-1.45,1.799,2.212, -.510,1.696,3.785),
    (.65, .80,1.824,2.176, 1.271,1.734,3.785),
    (.84,2.57,1.824,2.228, 2.860,1.747,3.777),
    (1., 4.12,1.795,2.382, 4.120,1.720,3.761),
])


def _house_side(side, u, t, inset=0):
    za,wa,ya,zb,wb,yb = HOUSE(u)
    return side*(lerp(wa,wb,t)+.020*sin(pi*t)-inset),lerp(ya,yb,t),lerp(za,zb,t)


def _windscreen(u,t,inset=0):
    x,y,z = _house_side(1,0,t)
    f = 2*u-1
    return x*f, y+.038*(1-f*f), z-lerp(.491,.295,t)*(1-f*f)+inset


def _glazing(m,p,point,cuts,facing,*,jamb,hem=.037):
    """Sash, inside and outside frame faces, glazing rebate, continuous glass."""
    for left,right in zip(cuts,cuts[1:]):
        lo,hi = left+jamb,right-jamb
        divisions_u = samples(lo,hi,.036)
        for u0,u1,v0,v1 in ((left,lo,0,1),(hi,right,0,1),(lo,hi,0,hem),(lo,hi,1-hem,1)):
            us = samples(u0,u1,.045)
            for d,look,mat in ((0,facing,"carbon"),(.074,mul(facing,-1),"carbon")):
                rows=[[point(u,v,d) for v in (v0,v1)] for u in us]
                _sheet(m,p[mat],_fair_rows(rows,.00085),look)
        for u,look in ((lo,(0,0,1)),(hi,(0,0,-1))):
            # A double return also gives the thin sliding panels a visible edge from inside.
            pts = [point(u,hem,d) for d in (0,.074)] + [point(u,1-hem,d) for d in (.074,0)]
            expected = sub(point(u+.0001,.5,0),point(u-.0001,.5,0))
            _face(m,p["rubber"],pts,expected if look[2]>0 else mul(expected,-1))
        for v,look in ((hem,(0,1,0)),(1-hem,(0,-1,0))):
            rows=[[point(u,v,0),point(u,v,.074)] for u in divisions_u]
            _sheet(m,p["rubber"],_fair_rows(rows,.00085),look)
        rows=[[point(u,v,.034) for v in (hem,.50,1-hem)] for u in divisions_u]
        _sheet(m,p["glass"],_fair_rows(rows,.00085),facing)


def _house(m,p):
    for side in (-1,1):
        flank = lambda u,t,d=0: _house_side(side,u,t,d)
        _glazing(m,p,flank,(0,.229,.464,.716,.886,1.),(side,0,0),jamb=.0062)
        apron = []
        cornice = []
        for u in samples(0,1,.028):
            x,y,z = flank(u,0)
            base = _deck(x,z)[1]-.017
            apron.append([(x+side*.055,base,z),(x+side*.083,lerp(base,y,.28),z),
                          (x+side*.061,y-.086,z),(x+side*.027,y-.026,z),(x,y,z)])
            x,y,z = flank(u,1)
            cornice.append([(x,y,z),(x+side*.027,y+.038,z),(x+side*.073,3.848,z-.025)])
        for j,key in enumerate(("pearl","pearl","inset","carbon")):
            _sheet(m,p[key],[r[j:j+2] for r in apron],(side,.1,0))
        _sheet(m,p["walnut"],[[r[0],(r[-1][0]-side*.068,r[-1][1]-.014,r[-1][2])] for r in apron],
               (-side,0,0))
        for j,key in enumerate(("carbon","pearl")):
            _sheet(m,p[key],[r[j:j+2] for r in cornice],(side,.2,0))
        _rail(m,p["metal"],[flank(u,.013,-.009) for u in samples(.018,.992,.037)],.012,8)
        # Inside the window the timber sill is broad enough to see the finish edge-on.
        _rail(m,p["walnut"],[flank(u,.009,.067) for u in samples(0,1,.04)],.035,10)

    _glazing(m,p,_windscreen,(0,.50,1),(0,.35,-1),jamb=.010)
    wind_us = samples(0,1,.028)
    apron = []
    for u in wind_us:
        x,y,z = _windscreen(u,0)
        base = _deck(x,z)[1]
        apron.append([(x,base-.009,z-.124),(x,y-.137,z-.124),(x,y-.062,z-.089),(x,y,z)])
    for j,key in enumerate(("pearl","inset","carbon")):
        _sheet(m,p[key],[r[j:j+2] for r in apron],(0,.35,-1))
    # Finish the inboard face below the wraparound glass. The deep padded shelf
    # meets the panel apron and screens the back of the foredeck from the helm.
    inner=[]
    for u in wind_us:
        x,y,z=_windscreen(u,0)
        floor=_deck(x,z+.20)[1]
        inner.append([(x,y,z),(x*.991,y-.006,z+.238),(x*.983,y-.063,z+.262),
                      (x*.986,floor-.008,z+.210)])
    for j,key in enumerate(("carbon","leather","walnut")):
        _sheet(m,p[key],[r[j:j+2] for r in inner],(0,1,0) if j==0 else (0,.05,1))
    _rail(m,p["welt"],[r[2] for r in inner],.009,8)
    _sheet(m,p["carbon"],[[_windscreen(u,1),add(_windscreen(u,1),(0,.081,.013))]
                          for u in wind_us],(0,.2,-1))
    for u,sgn in ((.26,-1),(.72,1)):
        tube(m,p["carbon"],[_windscreen(u,.065,-.032),_windscreen(u+sgn*.07,.27,-.052),
                            _windscreen(u+sgn*.012,.47,-.050)],.011,8)
        tube(m,p["rubber"],[_windscreen(b,.47+sgn*(b-u)*1.48,-.049)
                            for b in samples(u-.115,u+.115,.026)],.014,8)

    # One aft door is parked over the port fixed pane; the open sill is 1.35 m wide.
    for x0,x1,z in ((-1.754,-.69,4.114),(.682,1.754,4.114),(-1.741,-.716,4.195)):
        def stern_glass(u,t,d=0):
            return lerp(x0,x1,u),lerp(SOLE+.037,3.754,t),z-d
        _glazing(m,p,stern_glass,(0,1),(0,0,1),jamb=.036,hem=.024)
        for x in (x0,x1):
            _panel(m,p["carbon"],(x,(SOLE+3.777)*.5,z-.030),(.063,3.777-SOLE,.107),.018)
    for y,h in ((SOLE+.014,.039),(3.794,.113)):
        _panel(m,p["metal"],(0,y,4.142),(3.57,h,.163),min(.023,h*.36))
    for x in (-.790,.746):
        tube(m,p["metal"],[(x,2.311,4.201),(x,2.344,4.267),(x,2.612,4.267),(x,2.648,4.201)],.018,10)
    for side in (-1,1):
        _panel(m,p["walnut"],(side*1.737,2.755,4.068),(.097,2.02,.106),.023)


UPPER = Profile([(-3.99,1.551),(-3.86,1.791),(-3.32,1.980),(-1.0,2.118),
                 (2.12,2.168),(4.03,2.204),(4.47,2.207),(5.90,2.131),(6.31,1.990),(6.49,1.773)])
CANOPY = Profile([(-2.87,1.390),(-2.73,1.610),(-2.02,1.743),(-.23,1.843),
                  (1.86,1.858),(3.20,1.778),(3.63,1.650),(3.81,1.395)])
STAIR_X = -1.735
UPPER_STEPS = 13
UPPER_BACK = 7.60
UPPER_GO = .244


def _fly_limits(z):
    width = UPPER(z)[0]
    return -width+.996*smooth(4.37,4.68,z),width


def _fly_top(x,z):
    w = UPPER(z)[0]
    f = clamp(abs(x)/w)
    zz = z+.257*f*f*(1-smooth(-3.99,-3.04,z))-.189*f*f*smooth(5.68,6.49,z)
    return x,FLY+.017*(1-f*f)-.008*smooth(4.3,6.49,z),zz


def _canopy_limits(z):
    return -CANOPY(z)[0],CANOPY(z)[0]


def _canopy_top(x,z):
    f = clamp(abs(x)/CANOPY(z)[0])
    bow = 1-smooth(-2.87,-1.84,z)
    stern = smooth(2.40,3.81,z)
    return x,6.184+.085*(1-f*f)+.058*bow+.039*stern,z+.282*f*f*bow-.276*f*f*stern


def _slab(m,p,zs,limits,top,thickness,wood):
    rows = [[top(lerp(*limits(z),f),z) for f in samples(0,1,.1)] for z in zs]
    if wood:
        _deck_field(m,p,zs,limits,top,.119,.135)
    else:
        _sheet(m,p["pearl"],rows,(0,1,0))
    _sheet(m,p["inset"],[[add(q,(0,-thickness,0)) for q in line] for line in rows],(0,-1,0))
    ring = rows[0]+[r[-1] for r in rows[1:]]+list(reversed(rows[-1][:-1]))+[r[0] for r in reversed(rows[1:-1])]
    exterior = []
    for i,pt in enumerate(ring):
        before,after = ring[i-1],ring[(i+1)%len(ring)]
        tangent = add(unit(sub(pt,before)),unit(sub(after,pt)))
        exterior.append(unit((tangent[2],0,-tangent[0])))
    lips = []
    for out,depth in ((0,0),(.018,.08),(.036,.23),(.030,.51),(.006,.645),(-.008,.77),(0,1)):
        lips.append([add(add(q,mul(n,out)),(0,-thickness*depth,0)) for q,n in zip(ring,exterior)])
    for low,high,mat in zip(lips,lips[1:],("pearl","pearl","pearl","metal","carbon","inset")):
        for i in range(len(ring)):
            _face(m,p[mat],(low[i-1],low[i],high[i],high[i-1]),exterior[i])


def _foil(m,p,side,stations,key="pearl"):
    """An eased, teardrop-section structural blade, lofted between deck sockets."""
    rib = Profile(stations)
    rows = []
    angles = [tau*i/20 for i in range(20)]
    for y in divisions(rib.z,.19):
        x,z,width,length = rib(y)
        rows.append([(side*(x+.5*width*cos(t)*(1-.24*sin(t))),y,z+.5*length*sin(t)) for t in angles])
    normals = []
    for i,row in enumerate(rows):
        ns = []
        for j,t in enumerate(angles):
            a = sub(rows[min(i+1,len(rows)-1)][j],rows[max(0,i-1)][j])
            b = sub(row[(j+1)%len(row)],row[j-1])
            n = unit(cross(a,b))
            outward = (side*cos(t),0,sin(t))
            ns.append(n if dot(n,outward)>0 else mul(n,-1))
        normals.append(ns)
    for j,t in enumerate(angles):
        k = (j+1)%len(angles)
        _sheet(m,p[key],[[r[j],r[k]] for r in rows],(side*cos(t+.13),0,sin(t+.13)),
               [[r[j],r[k]] for r in normals])
    for row,look in ((rows[0],-1),(rows[-1],1)):
        x,z = sum(pt[0] for pt in row)/len(row),sum(pt[2] for pt in row)/len(row)
        for j in range(len(row)):
            _face(m,p[key],(row[j-1],row[j],(x,row[j][1],z)),(0,look,0))


def _roofs(m,p):
    _slab(m,p,divisions([*UPPER.z,4.37,4.68],.27),_fly_limits,_fly_top,.182,True)
    _slab(m,p,divisions(CANOPY.z,.255),_canopy_limits,_canopy_top,.146,False)
    for side in (-1,1):
        aft = .49 if side>0 else 0
        _foil(m,p,side,[(1.67,2.301,6.285+aft,.221,.72),(1.90,2.287,6.131+aft,.216,.64),
                        (2.44,2.263,5.595+aft,.174,.412),(3.16,2.216,4.833+aft,.162,.384),
                        (3.63,2.148,4.380+aft,.184,.517),(3.854,2.092,4.221+aft,.215,.651)])
        _foil(m,p,side,[(3.990,1.633,2.943,.15,.41),(4.43,1.680,2.826,.159,.43),
                        (5.03,1.689,2.296,.151,.353),(5.66,1.623,1.613,.134,.286),
                        (5.96,1.580,1.331,.164,.343),(6.112,1.533,1.267,.192,.550)])
        tube(m,p["metal"],[(side*1.494,4.136,-2.588),(side*1.502,4.733,-2.344),
                           (side*1.478,5.746,-1.927),(side*1.439,6.105,-1.764)],.035,12)
        for z in (-2.77,-1.11,.79,2.68,4.85,5.88):
            x = side*(.76 if side < 0 and z > 4.4 else 1.18)
            _downlight(m,p,x,_fly_top(x,z)[1]-.183,z,.060 if z<4 else .074)
        for z in (-2.04,-.23,1.62,3.05):
            _downlight(m,p,side*1.230,_canopy_top(side*1.23,z)[1]-.146,z,.046)
        # A flush inward-facing cove picks out the saloon joinery after sunset.
        _panel(m,p["walnut"],(side*1.568,3.788,.61),(.114,.077,6.14),.028)
        tube(m,p["warm"],[(side*1.503,3.765,z) for z in (-2.38,-1.12,1.40,3.57)],.011,8)

    # Teak headliner over the aft dining table with a warm cove on both sides.
    _panel(m,p["carbon"],(0,3.801,5.315),(1.450,.042,1.881),.052)
    for i in range(-4,5):
        x=i*.154
        _panel(m,p["margin" if i%3==0 else "teak"],(x,3.774,5.315),
               (.143,.030,1.830-.092*abs(i/4)**2),.016)
    for x in (-.731,.731):
        tube(m,p["warm"],[(x,3.784,4.52),(x,3.784,6.064)],.008,8)

    # Graphite sliding canvas panel with three flat reinforcing bows and two tracks.
    def canvas(x,z,lift):
        return add(_canopy_top(x,z),(0,lift,0))
    ring = _rect(2.14,3.07,.226,6)
    center_z = -.425
    roof_rows=[]
    for z in divisions([b+center_z for a,b in ring],.16):
        corner=max(0,abs(z-center_z)-(1.535-.226))
        w=1.07-.226+sqrt(max(0,.226**2-corner**2))
        roof_rows.append([canvas(w*f,z,.017) for f in samples(-1,1,.143)])
    _sheet(m,p["carbon"],roof_rows,(0,1,0))
    for x in (-1.083,1.083):
        tube(m,p["metal"],[canvas(x,z,.019) for z in samples(-1.91,1.07,.27)],.012,8)
    for z in (-1.29,-.53,.24,.89):
        tube(m,p["rubber"],[canvas(x,z,.026) for x in samples(-1.00,1.00,.20)],.008,6)

    m.cyl(p["metal"],(0,6.345,2.09),.159,.163,24)
    m.cyl(p["carbon"],(0,6.453,2.09),.323,.094,36,.355)
    ellipsoid(m,p["pearl"],(0,6.529,2.09),(.403,.155,.403),36,11)
    for x in (-.59,.59):
        y = _canopy_top(x,2.83)[1]
        m.cyl(p["metal"],(x,y+.040,2.83),.065,.077,16,.049)
        tube(m,p["carbon"],[(x,y+.050,2.83),(x+.012,6.596,2.90)],.024,10)
        tube(m,p["inset"],[(x+.012,6.585,2.90),(x+.026,7.122,3.006),
                            (x+.043,7.432,3.103)],.011,8)
    tube(m,p["metal"],[(0,6.24,2.93),(0,6.83,3.08),(0,6.93,3.08)],.030,12)
    m.cyl(p["carbon"],(0,6.945,3.08),.055,.046,16)
    m.cyl(p["warm"],(0,7.009,3.08),.045,.088,16,.037)


def _wheel(m,p,x,y,z):
    def at(u,v,d=0):
        return x+u,y+.881*v+.473*d,z-.473*v+.881*d
    points = [at(.203*cos(tau*i/36),.203*sin(tau*i/36)) for i in range(36)]
    tube(m,p["carbon"],points,.020,10,True)
    for angle in (.12,pi-.12,-pi/2):
        c,s = cos(angle),sin(angle)
        m.beam(p["metal"],at(.040*c,.040*s,-.040),at(.191*c,.191*s,0),.029,.018)
    tube(m,p["metal"],[at(0,0,-.17),at(0,0,-.03)],.045,14)
    ellipsoid(m,p["carbon"],at(0,0,-.015),(.062,.062,.054),18,8)
    ellipsoid(m,p["gold"],at(0,0,.026),(.024,.024,.016),12,5)


def _helm(m,p,x,y,z,width):
    # The instruments share the same mounting plane. The wheel is tilted towards the seat.
    _across(m,p["walnut"],[(z-.41,y+.003),(z+.18,y+.003),(z+.11,y+.52),
                            (z+.29,y+.66),(z+.02,y+.91),(z-.41,y+.86)],x-width*.44,x+width*.44)
    dash = [(z-.46,y+.75),(z-.42,y+1.115),(z-.17,y+1.179),(z+.047,y+1.146),
            (z+.333,y+.862),(z+.357,y+.751),(z+.22,y+.674),(z-.28,y+.67)]
    _across(m,p["carbon"],dash,x-width*.5,x+width*.5)
    def panel(a,b,d=.004):
        return x+a, y+.865+b*.278+d*.707, z+.332-b*.280+d*.707
    def display(a,b,w,h,mat,d):
        _face(m,p[mat],[panel(a+du,b+dv,d) for du,dv in _rect(w,h,.026,3)],(0,1,1))
    for i,offset in enumerate((-width*.221,width*.158)):
        w = width*.329
        display(offset,.58,w+.037,.57,"metal",.006)
        display(offset,.58,w+.025,.556,"rubber",.009)
        display(offset,.58,w,.496,"screen",.012)
        if i==0:
            for mult in (1.,.72):
                chart = [(-.45,-.18),(-.28,-.04),(-.19,-.09),(-.046,.03),(.13,.01),(.28,.14),(.45,.16)]
                tube(m,p["welt"],[panel(offset+t*w,.58+v*mult,.017) for t,v in chart],.0028,6)
            tube(m,p["warm"],[panel(offset-.31*w,.41,.018),panel(offset-.04*w,.56,.018),
                              panel(offset+.20*w,.62,.018)],.0030,6)
        else:
            for j in range(7):
                a = pi*(.15+.70*j/6)
                tube(m,p["linen"],[panel(offset+cos(a)*r*w,.50+sin(a)*r*.58,.017)
                                   for r in (.277,.350)],.0031,6)
            tube(m,p["warm"],[panel(offset,.51,.017),panel(offset+.122*w,.64,.017)],.004,6)
    for j in range(6):
        a = width*(-.40+j*.112)
        _face(m,p["metal"],[panel(a+d,.122+h,.008) for d,h in ((0,0),(.059,0),(.059,.068),(0,.068))],(0,1,1))
    _wheel(m,p,x-width*.183,y+.81,z+.501)
    for j in range(2):
        tx = x+width*.334+j*.047
        tube(m,p["metal"],[(tx,y+.815,z+.346),(tx,y+.943,z+.396),(tx,y+.997,z+.386)],.012,8)
        ellipsoid(m,p["carbon"],(tx,y+1.004,z+.381),(.026,.030,.049),12,6)
    tube(m,p["metal"],[(x-width*.404,y+.181,z+.204),(x-width*.404,y+.204,z+.264),
                       (x+width*.29,y+.204,z+.264),(x+width*.29,y+.181,z+.204)],.019,8)


def _chair(m,p,x,y,z):
    m.cyl(p["metal"],(x,y+.025,z),.164,.050,24,.136)
    m.cyl(p["carbon"],(x,y+.192,z),.070,.308,16)
    m.cyl(p["metal"],(x,y+.304,z),.052,.226,16)
    _panel(m,p["carbon"],(x,y+.407,z),(.585,.113,.568),.048)
    _squab(m,p,x,y+.429,z-.012,.568,.551,.123,mat="leather")
    _panel(m,p["leather"],(x,y+.785,z+.233),(.553,.533,.142),.062)
    _panel(m,p["linen"],(x,y+.814,z+.160),(.454,.405,.071),.034)
    for dz in (-.122,.12):
        tube(m,p["metal"],[(x+dz,y+1.041,z+.242),(x+dz,y+1.096,z+.244)],.014,8)
    _panel(m,p["leather"],(x,y+1.150,z+.242),(.337,.149,.124),.047)
    for side in (-1,1):
        tube(m,p["metal"],[(x+side*.263,y+.463,z+.084),(x+side*.300,y+.674,z+.066),
                           (x+side*.300,y+.684,z-.121)],.016,8)
        _panel(m,p["leather"],(x+side*.299,y+.703,z-.038),(.070,.052,.296),.021)


def _table(m,p,x,y,z,width,length,height,top="walnut"):
    for dz in (-.242*length,.242*length):
        m.cyl(p["metal"],(x,y+.016,z+dz),.093,.030,16,.075)
        m.cyl(p["metal"],(x,y+height*.48,z+dz),.039,height*.91,14)
    _panel(m,p["margin"],(x,y+height-.039,z),(width,.054,length),.026)
    _panel(m,p[top],(x,y+height-.010,z),(width-.016,.037,length-.016),.017)


def _tap(m,p,x,y,z):
    m.cyl(p["metal"],(x,y+.023,z),.034,.046,16)
    tube(m,p["metal"],[(x,y+.036,z),(x,y+.192,z),(x,y+.222,z-.013),(x,y+.244,z-.046),
                       (x,y+.246,z-.116),(x,y+.230,z-.149),(x,y+.181,z-.163)],.013,10)
    tube(m,p["metal"],[(x+.021,y+.049,z),(x+.073,y+.075,z+.007)],.010,8)


def _bar(m,p,x,y,z,width,length):
    # An inset basin is formed by four countertop pieces and a real recessed bowl.
    _panel(m,p["walnut"],(x,y+.414,z),(width-.035,.809,length-.039),.038)
    h = y+.854
    bx,bz = x,z-.14*length
    sw,sl = .325,.386
    for a,b in ((x-width/2,bx-sw/2),(bx+sw/2,x+width/2)):
        _panel(m,p["inset"],((a+b)*.5,h,z),(b-a,.060,length),.018)
    for a,b in ((z-length/2,bz-sl/2),(bz+sl/2,z+length/2)):
        _panel(m,p["inset"],(bx,h,(a+b)*.5),(sw,.060,b-a),.010)
    pool = _rect(sw,sl,.040,3)
    for i in range(len(pool)):
        a,b = pool[i-1],pool[i]
        pts = [(bx+a[0],h+.026,bz+a[1]),(bx+b[0],h+.026,bz+b[1]),
               (bx+.78*b[0],h-.095,bz+.78*b[1]),(bx+.78*a[0],h-.095,bz+.78*a[1])]
        _face(m,p["metal"],pts,(-a[0],.25,-a[1]))
        _face(m,p["carbon"],(pts[2],pts[3],(bx,h-.098,bz)),(0,1,0))
    tube(m,p["metal"],[(bx+a,h+.030,bz+b) for a,b in pool],.007,8,True)
    _tap(m,p,bx+.102,h+.030,bz+sl*.5+.065)
    for i in range(3):
        zz = z+length*(-.324+i*.324)
        _panel(m,p["margin"],(x-width*.5+.004,y+.432,zz),(.029,.686,length*.307),.012)
        tube(m,p["metal"],[(x-width*.5-.006,y+.651,zz-.056),(x-width*.5-.035,y+.652,zz-.045),
                           (x-width*.5-.035,y+.652,zz+.046),(x-width*.5-.006,y+.651,zz+.056)],.007,8)


def _saloon(m,p):
    y = SOLE
    _panel(m,p["walnut"],(-1.298,y+.205,.626),(.732,.392,3.596),.052)
    for z in (-.723,.192,1.107,2.025):
        _squab(m,p,-1.303,y+.363,z,.742,.891,.149)
        _panel(m,p["leather"],(-1.596,y+.673,z),(.163,.443,.890),.070)
        _panel(m,p["linen"],(-1.497,y+.702,z),(.081,.337,.842),.038)
    _panel(m,p["walnut"],(-.915,y+.200,2.58),(1.435,.383,.62),.050)
    for x in (-1.258,-.558):
        _squab(m,p,x,y+.364,2.615,.683,.62,.150)
        _panel(m,p["leather"],(x,y+.659,2.891),(.684,.417,.141),.061)
    _panel(m,p["twill"],(-1.389,y+.744,-.991),(.145,.322,.365),.066,-12)
    _table(m,p,-.468,y,.955,.635,1.396,.541)
    # A thin slatted oak bulkhead screens the lower companionway without closing the saloon view.
    for x in (-1.34,-1.19,-1.04,-.89):
        _panel(m,p["walnut"],(x,2.760,-1.286),(.039,2.04,.080),.012)
    for z in (-1.925,-2.548):
        _panel(m,p["linen"],(-1.257,2.222,z),(.607,.16,.598),.064)
    _panel(m,p["walnut"],(-1.259,1.907,-2.245),(.623,.43,1.30),.041)
    _panel(m,p["walnut"],(-1.255,2.462,-3.22),(.713,.078,.565),.033)
    for u in (-.216,.216):
        m.box(p["linen"],(-1.242+u*.44,2.507,-3.20+u*.07),(.161,.006,.178),-16+u*41)
    _helm(m,p,.700,y,-3.165,1.362)
    _chair(m,p,.454,y,-1.846)
    _bar(m,p,1.380,y,1.999,.626,1.837)
    _panel(m,p["walnut"],(1.386,y+.444,-.073),(.599,.860,1.589),.040)
    _panel(m,p["inset"],(1.382,y+.911,-.061),(.623,.070,1.646),.027)
    for z in (-.471,.294):
        _panel(m,p["margin"],(1.076,y+.493,z),(.031,.647,.713),.014)
        tube(m,p["gold"],[(1.051,y+.674,z-.073),(1.028,y+.674,z-.054),
                          (1.028,y+.674,z+.054),(1.051,y+.674,z+.073)],.009,8)
    # Through the lower hull ports there are separate light lining panels and berth tops.
    for side in (-1,1):
        for z,length,x in ((-5.27,2.37,1.02),(-2.16,2.44,1.66),(.21,1.75,1.74),(3.25,1.72,1.81)):
            _panel(m,p["linen"],(side*x,.523,z),(.903,.204,length),.067)
            m.box(p["inset"],(side*(x-.476),.903,z),(.066,1.03,length+.060))
            m.box(p["walnut"],(side*x,.971,z+length*.5),(.998,1.13,.052))


def _foredeck(m,p):
    _deck_field(m,p,divisions(LINES.z,.34),lambda z:(-_lines(z)[0],_lines(z)[0]),_deck)
    for side in (-1,1):
        def lifeline(z,h):
            w, *_ = _lines(z)
            x = side*max(.078,w-.089)
            return x,_deck(x,z)[1]+h,z
        zs = samples(-10.045,5.25,.236)
        for height,radius in ((.847,.023),(.442,.012)):
            path=[lifeline(z,height) for z in zs]
            if height>.5:
                path.extend([lifeline(5.37,.811),lifeline(5.51,.713),lifeline(5.67,.532)])
            else:
                path.extend([lifeline(5.38,.421),lifeline(5.51,.366)])
            _rail(m,p["metal"],path,radius,10 if height>.5 else 8)
        for z in (-9.91,-8.785,-7.55,-6.27,-4.98,-3.61,-2.20,-.77,.67,2.14,3.65,5.20):
            x,y,_ = lifeline(z,0)
            _panel(m,p["metal"],(x,y+.010,z),(.088,.021,.134),.008)
            tube(m,p["metal"],[(x,y+.018,z),lifeline(z+.018,.46),lifeline(z+.051,.845)],.017,10)
        for z in (-8.314,-.472,4.879):
            x=side*(_lines(z)[0]-.227)
            _cleat(m,p,x,_deck(x,z)[1],z,.332 if z<-7 else .371)
        # Side running lights point outboard from genuine bases behind the windshield corners.
        x,y,z = _house_side(side,.191,.925)
        _panel(m,p["carbon"],(x+side*.023,y,z),(.076,.124,.263),.035)
        ellipsoid(m,p["red" if side<0 else "green"],(x+side*.068,y,z-.016),(.042,.039,.096),20,7)
        tube(m,p["metal"],[(x+side*.056,y+.052,z+.086),(x+side*.056,y+.055,z-.071),
                           (x+side*.045,y+.034,z-.115)],.009,8)

    # Twin bow mattresses have narrow foot ends and raised shoulder squabs.
    ring = _rect(1.543,2.013,.191,5)
    center_z=-6.531
    edge = [(x,_deck(x,z+center_z)[1],z+center_z) for x,z in ring]
    top = [(x,2.213,z) for x,y,z in edge]
    for i in range(len(edge)):
        out=(edge[i][0],.05,edge[i][2]-center_z)
        _face(m,p["pearl"],(edge[i-1],edge[i],top[i],top[i-1]),out)
        _face(m,p["inset"],(top[i-1],top[i],(0,2.213,center_z)),(0,1,0))
    for side in (-1,1):
        _squab(m,p,side*.364,2.223,-6.918,.696,1.130,.139,-.043)
        _squab(m,p,side*.371,2.177,-5.911,.722,.851,.141,.257)
        _panel(m,p["leather"],(side*.372,2.583,-5.597),(.481,.115,.202),.054)
        tube(m,p["metal"],[(side*.818,2.150,-6.882),(side*.838,2.292,-6.780),
                           (side*.850,2.386,-6.594),(side*.852,2.387,-6.184),
                           (side*.835,2.268,-6.040),(side*.813,2.125,-5.988)],.018,10)

    hz = -8.037
    outline = _rect(.693,.550,.101,5)
    pts = [add(_deck(x,z+hz),(0,.025,0)) for x,z in outline]
    for i in range(len(pts)):
        _face(m,p["carbon"],(pts[i-1],pts[i],add(_deck(0,hz),(0,.033,0))),(0,1,0))
    tube(m,p["metal"],pts,.019,10,True)
    for x in (-.210,.210):
        y = _deck(x,hz+.20)[1]
        _panel(m,p["metal"],(x,y+.056,hz+.20),(.106,.028,.049),.011)
    z = -9.241
    y = _deck(0,z)[1]
    _panel(m,p["metal"],(0,y+.038,z),(.267,.066,.453),.031)
    m.cyl(p["carbon"],(0,y+.101,z),.091,.079,18,.112)
    m.cyl(p["metal"],(0,y+.155,z),.118,.052,20,.099)
    for i in range(10):
        zz=z-.117-.058*i
        base=_deck(0,zz)[1]+.025
        if i%2:
            link=[(.034*cos(tau*j/10),base,zz+.048*sin(tau*j/10)) for j in range(10)]
        else:
            link=[(0,base+.023+.028*cos(tau*j/10),zz+.048*sin(tau*j/10)) for j in range(10)]
        tube(m,p["metal"],link,.006,6,True)
    for x in (-.074,.074):
        tube(m,p["metal"],[(x,_deck(x,-9.73)[1]+.021,-9.73),(x,2.403,-10.07),
                           (x,2.397,-10.281)],.016,10)


BRIDGE = Profile([
    (0.,-3.184,1.538,4.210,-2.676,1.472,4.862),
    (.24,-2.039,1.749,4.222,-1.779,1.689,4.811),
    (.56,-.612,1.865,4.183,-.442,1.798,4.666),
    (1.,1.736,1.924,4.121,1.791,1.858,4.498),
])


def _bridge_side(side,u,t,d=0):
    za,wa,ya,zb,wb,yb = BRIDGE(u)
    return side*(lerp(wa,wb,t)-d),lerp(ya,yb,t),lerp(za,zb,t)


def _bridge(m,p):
    def front(u,t,d=0):
        x,y,z = _bridge_side(1,0,t)
        f = 2*u-1
        return x*f,y+.044*(1-f*f),z-lerp(.377,.334,t)*(1-f*f)+d
    for side in (-1,1):
        side_panel=lambda u,t,d=0: _bridge_side(side,u,t,d)
        _glazing(m,p,side_panel,(0,.515,1),(side,0,0),jamb=.006,hem=.037)
        us = samples(0,1,.056)
        low = [side_panel(u,0) for u in us]
        _sheet(m,p["pearl"],[[(x+side*.043,_fly_top(x,z)[1],z),(x,y,z)] for x,y,z in low],(side,.1,0))
        tube(m,p["metal"],[side_panel(u,1) for u in us],.018,10)
        # A low moulded coaming folds down to the after terrace. Its top is capped with teak.
        end = 4.12 if side<0 else 4.98
        rows = []
        for z in samples(1.735,end,.125):
            u=(z-1.735)/(end-1.735)
            x=side*lerp(1.922,1.982,u)
            y=_fly_top(x,z)[1]
            cap=lerp(4.491,4.196,smooth(.28,1,u))
            rows.append([(x+side*.048,y,z),(x+side*.021,cap-.069,z),(x,cap,z),
                         (x-side*.094,cap,z),(x-side*.140,y,z)])
        for j,key in enumerate(("pearl","pearl","margin","inset")):
            _sheet(m,p[key],[r[j:j+2] for r in rows],(side,0,0) if j<2 else ((0,1,0) if j==2 else (-side,0,0)))
        for row,direction in ((rows[0],-1),(rows[-1],1)):
            _face(m,p["pearl"],row,(0,0,direction))
    _glazing(m,p,front,(0,.5,1),(0,.3,-1),jamb=.008,hem=.034)
    us=samples(0,1,.033)
    _sheet(m,p["pearl"],[[(x,_fly_top(x,z)[1]-.006,z-.057),(x,y,z)] for x,y,z in [front(u,0) for u in us]],
           (0,.25,-1))
    tube(m,p["metal"],[front(u,1) for u in us],.020,10)
    _helm(m,p,.489,FLY+.014,-2.117,1.466)
    _chair(m,p,.219,FLY+.012,-.979)
    _chair(m,p,1.006,FLY+.012,-.846)
    _panel(m,p["pearl"],(1.379,FLY+.198,2.451),(.725,.384,2.707),.078)
    for z in (1.567,2.454,3.338):
        _squab(m,p,1.377,FLY+.378,z,.734,.865,.148)
        _panel(m,p["leather"],(1.694,FLY+.626,z),(.124,.377,.865),.055)
    _panel(m,p["pearl"],(.914,FLY+.194,4.039),(1.648,.383,.664),.058)
    for x in (.506,1.327):
        _squab(m,p,x,FLY+.378,4.037,.782,.648,.148)
        _panel(m,p["leather"],(x,FLY+.635,4.315),(.782,.375,.138),.054)
    _table(m,p,.441,FLY+.013,2.580,.713,1.176,.642,"teak")
    _panel(m,p["pearl"],(-1.415,FLY+.400,1.195),(.634,.779,1.062),.057)
    _panel(m,p["teak"],(-1.415,FLY+.806,1.195),(.653,.064,1.083),.029)
    for z in (.951,1.435):
        _panel(m,p["inset"],(-1.087,FLY+.457,z),(.028,.580,.437),.011)
        tube(m,p["metal"],[(-1.069,FLY+.628,z-.052),(-1.041,FLY+.628,z-.040),
                           (-1.041,FLY+.628,z+.042),(-1.069,FLY+.628,z+.052)],.009,8)

    # Handrails enclose the stern terrace and the inboard edge of the exterior stairwell.
    contour=[(-1.136,4.725),(-1.143,5.035),(-1.130,5.63),(-1.093,6.108),(-.970,6.286),
             (-.710,6.400),(0,6.405),(.926,6.390),(1.529,6.315),(1.855,6.116),
             (1.994,5.749),(2.020,5.216),(2.021,4.566),(1.993,4.180)]
    for h,r in ((.752,.022),(.356,.012)):
        tube(m,p["metal"],[(x,_fly_top(x,z)[1]+h,z) for x,z in contour],r,10)
    for i in (0,2,4,6,8,10,12,13):
        x,z=contour[i]
        y=_fly_top(x,z)[1]
        m.cyl(p["metal"],(x,y+.011,z),.041,.023,12)
        tube(m,p["metal"],[(x,y+.02,z),(x,y+.750,z)],.016,8)


SWIM = Profile([(8.05,2.218),(8.44,2.411),(9.19,2.467),(9.74,2.399),(10.062,2.173),(10.191,1.878)])
STERN_STEPS = 6
STERN_GO = .264
STERN_X = 1.833


def _swim_top(x,z):
    f = x/SWIM(z)[0]
    return x,PLATFORM,z-.162*f*f*smooth(9.49,10.191,z)


def _upper_step(i):
    return UPPER_BACK-(i+.5)*UPPER_GO,lerp(SOLE,FLY+.008,(i+1)/UPPER_STEPS)


def _stern_step(i):
    return 8.144+i*STERN_GO,lerp(SOLE,PLATFORM,i/STERN_STEPS)


def _quarter_bulwark(m,p,side):
    outline=Profile([(5.19,.079),(5.47,.330),(5.76,.535),(6.09,.591),
                     (6.98,.550),(7.43,.451),(7.77,.265),(7.968,.087)])
    def at(z,v,inset=0):
        w=_lines(z)[0]
        x=w-.094-.028*v-inset
        return side*x,_deck(side*(w-.112),z)[1]-.010+outline(z)[0]*v,z
    a,b=6.340,6.959
    slot=Profile([(a,.541,.603),(a+.042,.484,.653),(a+.116,.462,.677),
                  (b-.116,.462,.677),(b-.042,.484,.653),(b,.541,.603)])
    for zfrom,zto,hole in ((outline.z[0],a,False),(a,b,True),(b,outline.z[-1],False)):
        zs=divisions([zfrom,zto,*[z for z in outline.z+slot.z if zfrom<z<zto]],.16)
        bands=((lambda z:0,lambda z:slot(z)[0]),(lambda z:slot(z)[1],lambda z:1)) if hole else ((lambda z:0,lambda z:1),)
        for lower,upper in bands:
            for d,look,key in ((0,side,"pearl"),(.115,-side,"inset")):
                _sheet(m,p[key],[[at(z,lower(z),d),at(z,upper(z),d)] for z in zs],(look,0,0))
        if hole:
            port=[(z,slot(z)[0]) for z in zs]+[(z,slot(z)[1]) for z in reversed(zs)]
            for i,(z,v) in enumerate(port):
                zz,vv=port[i-1]
                out=(0,.57-v,(a+b)*.5-z)
                _face(m,p["metal"],(at(zz,vv),at(z,v),at(z,v,.115),at(zz,vv,.115)),out)
            tube(m,p["metal"],[at(z,v,-.003) for z,v in port],.011,8,True)
        _sheet(m,p["margin"],[[at(z,1,-.005),at(z,1,.120)] for z in zs],(0,1,0))
    for z,look in ((outline.z[0],-1),(outline.z[-1],1)):
        _face(m,p["pearl"],(at(z,0),at(z,1),at(z,1,.115),at(z,0,.115)),(0,0,look))


def _drinks(m,p,x,y,z):
    _panel(m,p["walnut"],(x,y+.016,z),(.470,.034,.315),.049)
    ring=_rect(.452,.298,.040,3)
    tube(m,p["gold"],[(x+a,y+.035,z+b) for a,b in ring],.005,6,True)
    base=y+.034
    bx,bz=x-.118,z+.012
    for a,b,lo,hi,mat in ((0,.009,.046,.054,"metal"),(.009,.180,.054,.054,"inset"),
                            (.180,.211,.054,.034,"inset"),(.211,.241,.034,.031,"metal"),
                            (.241,.265,.032,.031,"walnut")):
        m.cyl(p[mat],(bx,base+(a+b)*.5,bz),lo,b-a,18,hi)
    for ox,oz in ((.022,-.068),(.125,.052)):
        cx,cz=x+ox,z+oz
        rings=[[(cx+r*cos(tau*j/16),base+h,cz+r*sin(tau*j/16)) for j in range(16)]
               for r,h in ((.029,.001),(.036,.090),(.033,.090),(.026,.011))]
        for i in range(3):
            for j in range(16):
                out=(cos(tau*(j-.5)/16),0,sin(tau*(j-.5)/16))
                look=out if i==0 else ((0,1,0) if i==1 else mul(out,-1))
                _face(m,p["crystal"],(rings[i][j-1],rings[i][j],rings[i+1][j],rings[i+1][j-1]),look)
        m.cyl(p["crystal"],(cx,base+.006,cz),.028,.009,16)


def _cockpit(m,p):
    # Aft settee leaves the starboard approach, port flybridge stair and sliding door clear.
    _panel(m,p["pearl"],(-.233,SOLE+.229,7.344),(2.151,.438,.776),.090)
    for x in (-.934,-.23,.474):
        _squab(m,p,x,SOLE+.402,7.321,.682,.738,.151,mat="linen")
        _panel(m,p["leather"],(x,SOLE+.710,7.650),(.685,.405,.148),.066)
        _panel(m,p["linen"],(x,SOLE+.731,7.566),(.628,.304,.075),.034)
    _table(m,p,-.133,SOLE,6.370,1.425,.683,.685,"teak")
    _drinks(m,p,-.318,SOLE+.694,6.364)
    _bar(m,p,1.407,SOLE,4.767,.705,.924)
    for side in (-1,1):
        _quarter_bulwark(m,p,side)

    # Open-riser fly stair with saddled treads and a landing cut out of the fly deck.
    for x in (STAIR_X-.373,STAIR_X+.373):
        m.beam(p["carbon"],(x,SOLE+.039,UPPER_BACK-.018),(x,FLY-.096,4.413),.079,.103)
        tube(m,p["metal"],[(x,SOLE+.020,UPPER_BACK+.053),(x,SOLE+.304,UPPER_BACK+.073),
                           (x,SOLE+.765,UPPER_BACK-.025),(x,SOLE+.873,UPPER_BACK-.169),
                           (x,FLY+.770,4.471),(x,FLY+.831,4.302),(x,FLY+.832,4.054)],.022,10)
        for i in (2,6,10,12):
            z,h=_upper_step(i)
            cap=lerp(SOLE+.831,FLY+.83,(UPPER_BACK-z)/(UPPER_BACK-4.302))
            tube(m,p["metal"],[(x,h-.092,z),(x,h+.191,z),(x,cap,z-.026)],.014,8)
    for i in range(UPPER_STEPS):
        z,h=_upper_step(i)
        _panel(m,p["inset"],(STAIR_X,h-.042,z),(.909,.079,.253),.024)
        _panel(m,p["teak"],(STAIR_X,h-.008,z+.002),(.884,.033,.251),.015)
        for dz in (.042,.083):
            m.box(p["caulk"],(STAIR_X,h+.010,z+dz),(.796,.004,.009))

    _slab(m,p,divisions(SWIM.z,.21),lambda z:(-SWIM(z)[0],SWIM(z)[0]),_swim_top,.174,True)
    for side in (-1,1):
        x=side*STERN_X
        for i in range(STERN_STEPS):
            z,h=_stern_step(i)
            m.box(p["pearl"],(x,(PLATFORM+h)*.5,z),(.903,h-PLATFORM,STERN_GO+.003))
            _panel(m,p["margin"],(x,h+.004,z),(.903,.034,STERN_GO+.004),.015)
            _panel(m,p["teak"],(x,h+.019,z),(.842,.018,STERN_GO-.033),.008)
            for dx in (-.277,0,.277):
                m.box(p["caulk"],(x+dx,h+.029,z),(.006,.003,STERN_GO-.048))
            if i%2 == 0:
                _panel(m,p["metal"],(x,h-.074,z+STERN_GO*.506),(.173,.046,.022),.010)
                _panel(m,p["warm"],(x,h-.076,z+STERN_GO*.545),(.115,.020,.013),.006)
        # Rounded transom shoulders terminate alongside the steps.
        _foil(m,p,side,[(.487,2.335,8.925,.143,1.225),(.725,2.351,8.771,.159,1.044),
                        (1.039,2.377,8.535,.166,.801),(1.360,2.409,8.287,.138,.555),
                        (1.655,2.415,8.106,.094,.291)],"pearl")
        tube(m,p["metal"],[(side*2.345,.560,9.546),(side*2.345,.784,9.489),
                           (side*2.359,.916,9.355),(side*2.414,1.880,8.132),
                           (side*2.408,1.908,7.999),(side*2.390,1.789,7.893)],.022,10)
        _cleat(m,p,side*2.451,_deck(side*2.451,7.493)[1],7.493,.35)

    # Flush engine-room access across the transom, with inset latch pockets and a boatyard wordmark.
    hatch = _rect(2.592,1.016,.135,6)
    def panel(x,y,gap):
        t=(y+.080)/(1.655+.080)
        pt = _transom(x/_skin(1,TRANSOM,t)[0],t)
        return x,y,pt[2]+gap
    perimeter=[panel(x,y+1.084,.018) for x,y in hatch]
    middle=panel(0,1.084,.021)
    for i in range(len(perimeter)):
        _face(m,p["hull"],(perimeter[i-1],perimeter[i],middle),(0,0,1))
    tube(m,p["rubber"],perimeter,.016,8,True)
    for x in (-1.077,1.077):
        ellipsoid(m,p["metal"],panel(x,1.236,.030),(.063,.034,.018),16,6)
        ellipsoid(m,p["carbon"],panel(x,1.236,.047),(.038,.013,.008),12,5)
    m.sign("L U C E R N A",(0,1.183,8.328),1.54,.211,180,"#e9dfc6")
    m.sign("L U M A   B A Y",(0,.967,8.328),.697,.084,180,"#bca47c")

    for x in (.978,1.395):
        tube(m,p["metal"],[(x,PLATFORM+.011,9.828),(x,PLATFORM+.086,9.915),
                           (x,PLATFORM+.114,10.038),(x,PLATFORM+.103,10.157),
                           (x,PLATFORM+.048,10.247),(x,PLATFORM-.016,10.295),
                           (x,-.309,10.295)],.022,10)
    for h in (.298,.077,-.151):
        tube(m,p["metal"],[(.978,h,10.295),(1.395,h,10.295)],.022,10)
        _panel(m,p["rubber"],(1.186,h+.013,10.296),(.313,.036,.080),.014)


def _running_gear(m,p):
    for side in (-1,1):
        x=side*1.092
        tube(m,p["metal"],[(x,-.445,3.96),(x,-.878,6.847),(x,-.945,7.291)],.050,16)
        for foot in (-.214,.214):
            m.beam(p["prop"],(x+foot,-.417,6.209),(x,-.853,6.645),.054,.094)
        tube(m,p["prop"],[(x,-.836,6.562),(x,-.867,6.757)],.088,20)
        hub=(x,-.916,7.089)
        tube(m,p["prop"],[(x,-.882,6.874),(x,-.938,7.241)],.102,22)
        ellipsoid(m,p["prop"],(x,-.945,7.253),(.080,.077,.113),20,8)
        for blade in range(5):
            sheets=[]
            for thickness in (-1,1):
                rows=[]
                for r,lead,trail,skew in ((.077,-.30,.28,0),(.143,-.31,.40,.025),(.271,-.26,.42,.126),
                                          (.404,-.182,.350,.287),(.457,-.101,.223,.384),(.466,-.039,.102,.426)):
                    points=[]
                    for v in (0,.23,.55,.80,1):
                        t=tau*blade/5 + side*(skew+lerp(lead,trail,v))
                        pitch=(v-.5)*lerp(.146,.066,(r-.077)/.389)
                        points.append((x+r*cos(t),hub[1]+r*sin(t),
                                       hub[2]+pitch+.037*r+thickness*(.007+.009*sin(pi*v))))
                    rows.append(points)
                _sheet(m,p["prop"],rows,(0,0,thickness))
                sheets.append(rows)
            for j in (0,4):
                _sheet(m,p["prop"],[[a[j],b[j]] for a,b in zip(*sheets)],(cos(tau*blade/5),sin(tau*blade/5),0))
            _sheet(m,p["prop"],list(zip(sheets[0][-1],sheets[1][-1])),(cos(tau*blade/5),sin(tau*blade/5),0))
        _foil(m,p,side,[(-1.315,1.092,7.709,.055,.317),(-1.243,1.092,7.690,.075,.458),
                        (-.889,1.092,7.607,.084,.510),(-.581,1.092,7.511,.067,.406)],"bottom")
        m.cyl(p["metal"],(x,-.529,7.394),.055,.231,14)


def _box(x,z,width,length,lo,hi):
    return ((x,(lo+hi)*.5,z),(width,hi-lo,length),0.)


def _collision():
    boxes=[]
    breaks=(-10.27,-9.73,-9.02,-8.22,-7.41,-6.50,-5.65,-5.24,-4.76,-4.10,-3.11,-1.21,1.65,4.20,6.07,7.19,8.071)
    for a,b in zip(breaks,breaks[1:]):
        z=(a+b)*.5
        w,sheer,_,_,keel=_lines(z)
        floor=_deck(0,z)[1]
        boxes.append(_box(0,z,max(.085,w*1.91),b-a,keel*.62,floor))
        if sheer > floor+.077:
            for side in (-1,1):
                boxes.append(_box(side*w*.860,z,w*.190,b-a,floor-.024,_deck(side*w*.901,z)[1]))
    boxes.extend([
        _box(0,.61,2.88,12.82,-.915,-.270),
        _box(0,-6.54,1.456,1.94,2.190,2.380),
        _box(-1.724,.345,.115,7.39,SOLE,3.795),_box(1.724,.345,.115,7.39,SOLE,3.795),
        _box(-1.228,4.134,1.106,.122,SOLE,3.813),_box(1.228,4.134,1.106,.122,SOLE,3.813),
        _box(0,-4.781,3.10,.248,1.857,2.692),_box(0,-4.508,3.09,.402,2.684,3.129),
        _box(0,-3.899,3.08,.519,3.119,3.795),
        _box(-1.29,.625,.735,3.601,SOLE,2.406),_box(-.91,2.600,1.438,.622,SOLE,2.416),
        _box(-.468,.955,.635,1.397,SOLE+.32,SOLE+.54),_box(1.38,1.999,.626,1.837,SOLE,2.563),
        _box(1.384,-.06,.622,1.629,SOLE,2.624),_box(.70,-3.160,1.342,.789,SOLE,2.822),
        _box(.454,-1.84,.564,.557,SOLE,2.675),_box(-1.266,-2.24,.611,1.29,SOLE,2.293),
        _box(-.234,7.344,2.154,.79,SOLE,2.514),_box(-.133,6.37,1.425,.683,SOLE+.47,SOLE+.687),
        _box(1.40,4.767,.71,.925,SOLE,2.564),_box(0,9.096,4.15,2.16,.304,PLATFORM),
        _box(0,9.32,4.62,1.35,.303,PLATFORM),_box(0,10.092,3.70,.195,.303,PLATFORM),
    ])
    for a,b in zip((-3.83,-3.46,-1.13,2.57,4.39,4.58,4.72,5.87),
                   (-3.46,-1.13,2.57,4.39,4.58,4.72,5.87,6.36)):
        x0,x1=_fly_limits((a+b)*.5)
        boxes.append(_box((x0+x1)*.5,(a+b)*.5,(x1-x0)-.071,b-a,FLY-.171,FLY+.008))
    boxes.extend([_box(.49,-2.12,1.44,.75,FLY,FLY+1.14),
                  _box(.22,-.98,.56,.58,FLY,FLY+1.01),_box(1.01,-.85,.56,.58,FLY,FLY+1.01),
                  _box(1.38,2.45,.735,2.73,FLY,FLY+.772),_box(.91,4.04,1.65,.665,FLY,FLY+.765),
                  _box(.44,2.58,.72,1.18,FLY+.42,FLY+.643),_box(-1.41,1.195,.64,1.06,FLY,FLY+.829),
                  _box(0,.42,3.37,6.3,6.084,6.252)])
    for i in range(UPPER_STEPS):
        z,h=_upper_step(i)
        boxes.append(_box(STAIR_X,z,.908,.250,h-.076,h+.009))
    for i in range(STERN_STEPS):
        z,h=_stern_step(i)
        for side in (-1,1):
            boxes.append(_box(side*STERN_X,z,.903,STERN_GO+.003,PLATFORM-.020,h+.028))
    return boxes


COLLIDERS = _collision()
DECK_PROBE = (.225,PLATFORM,9.884)
DETAIL_VIEW = ((1.036,3.260,7.682),(-.190,2.629,2.280))


def build(m):
    palette = _materials(m)
    _hull(m,palette)
    _foredeck(m,palette)
    _house(m,palette)
    _saloon(m,palette)
    _roofs(m,palette)
    _bridge(m,palette)
    _cockpit(m,palette)
    _running_gear(m,palette)

