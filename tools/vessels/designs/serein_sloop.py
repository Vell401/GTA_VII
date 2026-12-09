"""Serein 52, a California fractional-rig cruiser with a terracotta roached main."""
from functools import lru_cache
from math import atan2, cos, degrees, exp, pi, sin, sqrt, tau

from vehicles.geometry import Profile, add, clamp, cross, divisions, dot, lerp, mul, samples, smooth, sub, unit
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Serein 52"
CATEGORY = "Яхты"

SALOON_SOLE = .080
COCKPIT_SOLE = .530
FORWARD_BULKHEAD = -2.72
BERTH_FORWARD = -6.64
COMPANION_TREADS = [(2.036-.239*i, lerp(COCKPIT_SOLE,SALOON_SOLE,i/4)) for i in range(4)]
# The cambered coachroof is lower towards the sleeping cabin, higher over the saloon aisle.
SALOON_HEADLINER = ((-2.75,-2.30,1.860),(-2.30,-1.85,1.894),(-1.85,-1.08,1.924),
                   (-1.08,.04,1.953),(.04,.956,1.971))

# Stem, shoulders and quarters have progressively different sections at deck level.
# Below the openings the hull blocks stop at the cockpit sole or saloon sole.
COLLIDERS = [
    ((0, .54, -7.01), (.48, 1.53, 1.33), 0),
    ((0, .30, -5.88), (1.42, 1.93, 1.08), 0),
    ((0, .18, -4.87), (2.12, 2.00, 1.11), 0),
    ((0, (SALOON_SOLE-.92)/2, -.63), (2.95, SALOON_SOLE+.92, 7.59), 0),
    ((-1.72, .55, -.61), (.61, 1.09, 6.03), 0),
    ((1.72, .55, -.61), (.61, 1.09, 6.03), 0),
    ((0, .22, 4.52), (3.70, .62, 4.97), 0),
    ((0, .12, 7.35), (2.76, .52, .98), 0),
    ((-1.81, .78, 4.61), (.43, .52, 4.71), 0),
    ((1.81, .78, 4.61), (.43, .52, 4.71), 0),
    ((-.99, .75, 3.80), (.51, .44, 2.43), 0),
    ((.99, .75, 3.80), (.51, .44, 2.43), 0),
    ((-.84, 1.61, 1.48), (.56, .57, 1.06), 0),
    ((.84, 1.61, 1.48), (.56, .57, 1.06), 0),
    ((0, -1.53, -.13), (.23, 1.96, 1.63), 0),
    *[((0, (SALOON_SOLE+top)/2, z), (.855, top-SALOON_SOLE, .241), 0)
      for z,top in COMPANION_TREADS],
    *[((0, y+.024, (start+end)/2), (1.84, .048, end-start), 0)
      for start,end,y in SALOON_HEADLINER],
]
DECK_PROBE = (0, .53, 6.34)
DETAIL_VIEW = ((-1.04, 2.51, 7.66), (.16, 1.30, 2.09))

# Each design waterline station specifies half beam, sheer height and canoe-body draft.
STEM, STERN = -7.90, 7.86
LINES = Profile([
    (STEM, .021, 1.42, -.14), (-7.59, .168, 1.365, -.28),
    (-7.02, .457, 1.294, -.45), (-6.14, .856, 1.220, -.64),
    (-5.00, 1.340, 1.166, -.83), (-3.48, 1.810, 1.126, -1.01),
    (-1.47, 2.183, 1.088, -1.135), (.54, 2.325, 1.066, -1.134),
    (2.34, 2.355, 1.046, -1.037), (4.59, 2.299, 1.037, -.829),
    (6.32, 2.145, 1.057, -.601), (7.37, 1.996, 1.09, -.426),
    (STERN, 1.875, 1.114, -.355),
])
COACH = Profile([
    (-4.47, .28, 1.284), (-4.11, .645, 1.409), (-3.56, .956, 1.612),
    (-2.80, 1.192, 1.795), (-1.47, 1.371, 1.895), (-.18, 1.467, 1.930),
    (.93, 1.447, 1.947), (2.10, 1.293, 1.963),
])
WELL = Profile([(2.10, 1.293), (2.47, 1.494), (3.36, 1.575), (4.71, 1.590),
                (5.45, 1.679), (6.41, 1.658), (7.08, 1.487), (STERN, 1.12)])
FORE_HATCH = (-5.79, -4.99)
HELM_Z = 5.59


def _materials(m):
    mats = {
        "topsides": ("Deep petrol polyurethane", "#17565e", .255, .16),
        "underbody": ("Blue black antifouling", "#293e46", .73),
        "boot": ("Warm porcelain boot top", "#ece6cc", .32, .09),
        "gel": ("Warm bone gelcoat", "#eee9d9", .35, .08),
        "shadow": ("Blue graphite composite", "#293c40", .37, .16),
        "metal": ("Brushed duplex steel", "#a9b5b5", .255, .79),
        "alloy": ("Dark anodised spars", "#425558", .32, .63),
        "brass": ("Satin silicon bronze", "#aa8757", .34, .68),
        "caulk": ("Teak bedding and rebates", "#655249", .75),
        "teak": ("Silver honey teak", "#bc8c61", .64),
        "teak2": ("Quarter-sawn teak", "#c49369", .63),
        "oak": ("Oiled saloon oak", "#966648", .50),
        "seat": ("Salt flax woven upholstery", "#e0d1b3", .86),
        "piping": ("Flax piping and edge tape", "#b8aa8a", .80),
        "glass": ("Smoke blue toughened glass", "#729497", .145, .15, 0, .45),
        "dial": ("Marine instrument glass", "#38565b", .18, .24),
        "run": ("Unbleached polyester braid", "#d9c9a9", .81),
        "sheet": ("Patinated teal sheet", "#51898b", .83),
        "main": ("Sienna woven main", "#bd734e", .87),
        "main2": ("Sienna reversed fill", "#c17a54", .87),
        "mainseam": ("Copper folded tabling", "#ab6446", .82),
        "mainpatch": ("Cedar clew reinforcement", "#ce895e", .84),
        "jib": ("Parchment woven jib", "#e9dec3", .89),
        "jib2": ("Parchment reversed fill", "#e2d6b9", .89),
        "jibseam": ("Sand crosscut seams", "#c4b393", .83),
        "red": ("Port ruby glass", "#f35b50", .17, .05, .72),
        "green": ("Starboard emerald glass", "#55d795", .17, .05, .70),
        "lamp": ("Opal saloon and mast lamps", "#ffe4a8", .25, 0, .52),
    }
    return {key: m.mat(*description) for key, description in mats.items()}


def _oriented(m, material, points, outward, normals=None):
    # Clipping a strake to the king plank or cockpit edge can collapse one corner.
    vertices = []
    ns = []
    for i, point in enumerate(points):
        if not vertices or dot(sub(point, vertices[-1]), sub(point, vertices[-1])) > 1e-14:
            vertices.append(point)
            if normals:
                ns.append(normals[i])
    if len(vertices) > 2 and dot(sub(vertices[0], vertices[-1]), sub(vertices[0], vertices[-1])) < 1e-14:
        vertices.pop()
        if ns:
            ns.pop()
    if len(vertices) < 3:
        return
    face = cross(sub(vertices[1], vertices[0]), sub(vertices[2], vertices[0]))
    if dot(face, outward) < 0:
        vertices.reverse()
        ns.reverse()
    m._face(material, vertices, normals=ns)


def _blend(a, b, t):
    return tuple(lerp(x, y, t) for x, y in zip(a, b))


def _loft(m, mat, rows, outward):
    for a, b in zip(rows, rows[1:]):
        for i in range(len(a)-1):
            _oriented(m, mat, (a[i], b[i], b[i+1], a[i+1]), outward)


def _joinery(m, mat, center, size, radius):
    """Horizontal joiner's rails, cabinet bodies and tailored saloon cushions."""
    x,y,z = center
    w,h,d = (value/2 for value in size)
    edge = min(radius,w*.72,d*.72)
    roll = min(h*.77,edge*.71)
    path = [(w-edge,d-edge,0),(-w+edge,d-edge,pi/2),
            (-w+edge,-d+edge,pi),(w-edge,-d+edge,3*pi/2)]
    profile = ((-h,roll,-.86),(-h+roll,0,0),(h-roll,0,0),(h,roll,.86))
    rings = []
    for level,inset,ny in profile:
        ring = []
        for cx,cz,start in path:
            for t in (0,pi/4,pi/2):
                nx,nz = cos(start+t),sin(start+t)
                point = (x+cx+(edge-inset)*nx,y+level,z+cz+(edge-inset)*nz)
                ring.append((point,unit((nx*(1-abs(ny)),ny,nz*(1-abs(ny))))))
        rings.append(ring)
    for before,after in zip(rings,rings[1:]):
        for j in range(len(before)):
            points,ns = zip(before[j-1],before[j],after[j],after[j-1])
            _oriented(m,mat,points,ns[0],ns)
    for i,up in ((0,-1),(-1,1)):
        _oriented(m,mat,[p for p,n in rings[i]],(0,up,0))


@lru_cache(maxsize=16384)
def _lines(z):
    return LINES(z)


def _hull(z, y, side):
    w, top, bottom = _lines(z)
    t = clamp((y-bottom)/(top-bottom))
    exponent = lerp(.67, .30, smooth(-7.35, 5.17, z))
    fullness = (t*(2-t))**exponent
    # Hollow forward sections, then a soft running chine and a little tumblehome aft.
    fullness *= 1 - .103*(1-smooth(-6.9, -.8, z))*(1-t)
    fullness += .028*smooth(-.1, 4, z)*sin(pi*t)**2
    rake = .385*exp(-((z-STEM)/1.52)**2) - .435*exp(-((z-STERN)/1.63)**2)
    return side*w*fullness, y, z+rake*(1-t)**1.17


def _deck(x, z, offset=0):
    w, sheer, _ = _lines(z)
    return (x, sheer + .055*clamp(w/.60)*(1-clamp(abs(x)/w)**2) + offset, z)


def _hull_body(m, a):
    ports = ((-3.23,-2.14),(-1.99,-.61),(.27,1.48))
    zs = divisions([*LINES.z,*[z for pair in ports for z in pair]], .26)
    def section(z, side):
        _, h, k = _lines(z)
        ys = [k+(min(-.03,h)-k)*t for t in (0,.021,.075,.17,.32,.52,.76,1)]
        ys += [.054, .115, .145, .33, .48, .74, h-.174, h-.151, h-.055, h]
        result = []
        for y in ys:
            point = _hull(z,y,side)
            dz = sub(_hull(min(STERN,z+.001),y,side),_hull(max(STEM,z-.001),y,side))
            dy = sub(_hull(z,min(h,y+.0003),side),_hull(z,max(k,y-.0003),side))
            normal = unit(mul(cross(dy,dz),side)) if y > k+1e-5 else (0,-1,0)
            result.append((point,normal))
        return result
    for side in (-1,1):
        stations = [section(z,side) for z in zs]
        for i,(lo,hi) in enumerate(zip(stations,stations[1:])):
            for j in range(len(lo)-1):
                if j == 12 and any(za < (zs[i]+zs[i+1])*.5 < zb for za,zb in ports):
                    continue
                points,normals = zip(lo[j],lo[j+1],hi[j+1],hi[j])
                mat = "underbody" if j < 8 else "boot" if j in (8,14) else "topsides"
                _oriented(m,a[mat],points,normals[1],normals)
        # A raked, open transom with a low central swim sill.
        end = stations[-1]
        levels = sorted({point[1] for point,_ in end} | {.38})
        for yl,yh in zip(levels,levels[1:]):
            el,eh = _hull(STERN,yl,side),_hull(STERN,yh,side)
            il = (side*1.12 if yl >= .38-1e-6 else 0,yl,el[2])
            ih = (il[0],yh,eh[2])
            finish = "underbody" if yh <= .054 else "boot" if yh <= .115 else "topsides"
            _oriented(m,a[finish],(el,eh,ih,il),(0,0,1))
        # Slim forefoot closes against its stem band.
        for (lo,_),(hi,_) in zip(stations[0],stations[0][1:]):
            _oriented(m,a["metal"],(lo,hi,(0,hi[1],hi[2]),(0,lo[1],lo[2])),(0,0,-1))
        path = [_deck(side*(_lines(z)[0]-.008),z,.005) for z in divisions(LINES.z,.39)]
        tube(m,a["gel"],path,.024,8)
        for za,zb in ports:
            _deadlight(m,a,za,zb,side)
        z,y = 3.27,.802
        x,y,at_z = _hull(z,y,side)
        tangent = sub(_hull(z+.01,y,side),_hull(z-.01,y,side))
        normal = unit(mul((tangent[2],0,-tangent[0]),side))
        m.sign("S E R E I N",(x+normal[0]*.026,y,at_z+normal[2]*.026),
               1.17,.131,degrees(atan2(-normal[0],-normal[2])),"#e5d6b3")


def _deadlight(m,a,za,zb,side):
    outline = [za+(1-cos(pi*.5*i/6))*.115 for i in range(7)]
    zs = sorted(set([*outline,*samples(za+.115,zb-.115,.17),*[zb-(z-za) for z in outline]]))
    rows = {key:[] for key in ("lower","upper","bottom lip","top lip","pane")}
    for z in zs:
        end = min(z-za,zb-z)
        half = .111*sqrt(max(0,1-(1-clamp(end/.115))**2))
        center = .61+.011*(z-za)/(zb-za)
        def place(y,inset=0):
            x,y,pz = _hull(z,y,side)
            return x-side*inset,y,pz
        low,high = center-half,center+half
        glass_low,glass_high = center-half*.79,center+half*.79
        rows["lower"].append([place(.48),place(low)])
        rows["upper"].append([place(high),place(.74)])
        rows["bottom lip"].append([place(low),place(glass_low,.046)])
        rows["top lip"].append([place(glass_high,.046),place(high)])
        rows["pane"].append([place(glass_low,.046),place(glass_high,.046)])
    for key,mat in (("lower","topsides"),("upper","topsides"),("top lip","shadow"),
                    ("bottom lip","shadow"),("pane","glass")):
        _loft(m,a[mat],rows[key],(side,0,0))


def _inner_edge(z, region):
    if region == "hatch":
        return .39
    if region == "coach":
        return COACH(z)[0]-.012
    if region == "well":
        return WELL(z)[0]
    return 0


def _decking(m, a):
    regions = ((STEM,FORE_HATCH[0],"fore"),(*FORE_HATCH,"hatch"),
               (FORE_HATCH[1],COACH.z[0],"fore"),(COACH.z[0],COACH.z[-1],"coach"),
               (WELL.z[0],STERN,"well"))
    for side in (-1,1):
        for za,zb,region in regions:
            zs = divisions([za,zb,*[z for z in (*LINES.z,*COACH.z,*WELL.z) if za<z<zb]],.31)
            def deck_row(z):
                inner,w = _inner_edge(z,region),_lines(z)[0]
                return [_deck(side*lerp(inner,w,t),z) for t in (0,.5,1)]
            _loft(m,a["gel"],[deck_row(z) for z in zs],(0,1,0))
            def bank(z):
                w = _lines(z)[0]
                inner = _inner_edge(z,region)
                end = max(0,w-.120)
                return min(end,inner + (.018 if region == "fore" else .049)),end
            # Bent planks reference the sheer and nib into the king plank and cover boards.
            base = []
            for z in zs:
                inner,outer = bank(z)
                base.append([_deck(side*lerp(inner,outer,u),z,.007) for u in (0,.5,1)])
            _loft(m,a["caulk"],base,(0,1,0))
            for plank in range(24):
                pitch = .099
                za_joint = -6.4 + (plank%4)*1.17
                breaks = sorted([za,zb]+[za_joint+4.71*i for i in range(-1,4) if za<za_joint+4.71*i<zb])
                for part,(start,end) in enumerate(zip(breaks,breaks[1:])):
                    keys = [start+.003,*[z for z in zs if start+.003<z<end-.003],end-.003]
                    rows = []
                    for z in keys:
                        inner,outer = bank(z)
                        x0 = max(inner,outer-(plank+1)*pitch+.003)
                        x1 = max(inner,outer-plank*pitch-.003)
                        rows.append([_deck(side*x,z,.014) for x in (x0,x1)])
                    _loft(m,a["teak2" if (plank*7+part)%5 in (1,4) else "teak"],rows,(0,1,0))


def _foil(m, mat, rows):
    # NACA-like sections retain a rounded leading edge and a fine trailing edge.
    rings = []
    for y,cx,z0,chord,thick in rows:
        ring = []
        for j in range(40):
            angle = tau*j/40
            t = (1-cos(angle))/2
            half = 5*thick*(.297*sqrt(t)-.126*t-.352*t*t+.284*t**3-.1015*t**4)
            ring.append((cx+(half if j<20 else -half),y,z0+chord*t))
        rings.append(ring)
    for lower,upper in zip(rings,rings[1:]):
        for j in range(len(lower)):
            k = (j+1)%len(lower)
            m._face(mat,(lower[j],upper[j],upper[k],lower[k]))
    for ring,up in ((rings[0],-1),(rings[-1],1)):
        middle = tuple(sum(p[k] for p in ring)/len(ring) for k in range(3))
        for j in range(len(ring)):
            _oriented(m,mat,(middle,ring[j-1],ring[j]),(0,up,0))


def _appendages(m, a):
    _foil(m,a["underbody"],[(-2.51,0,-.82,1.53,.174),(-2.37,0,-.88,1.55,.173),
                            (-1.41,0,-1.12,1.86,.24),(-1.06,0,-1.30,2.14,.323),
                            (-.97,0,-1.46,2.42,.37)])
    ellipsoid(m,a["underbody"],(0,-2.53,-.01),(.274,.215,1.55),36,12)
    _foil(m,a["underbody"],[(-1.86,0,5.67,.43,.075),(-1.77,0,5.53,.65,.092),
                            (-.96,0,5.23,.84,.127),(-.58,0,5.09,.92,.162),
                            (-.50,0,5.11,.84,.152)])
    tube(m,a["metal"],[(0,-.74,2.74),(0,-1.17,3.54)],.036,14)
    tube(m,a["underbody"],[(0,-.74,3.27),(0,-1.126,3.48)],.058,10)
    ellipsoid(m,a["brass"],(0,-1.169,3.55),(.072,.070,.141),20,10)
    # Three feathered propeller blades with pitch and thickness on each face.
    for i in range(3):
        angle = tau*i/3
        upper,lower = [],[]
        for r,w,sweep in ((.043,.038,0),(.127,.072,.10),(.208,.066,.25),(.244,.019,.41)):
            def point(sign,depth):
                t = angle+sweep
                lateral = sign*w
                return (r*cos(t)-lateral*sin(t),-1.168+r*sin(t)+lateral*cos(t),3.56+.53*lateral+depth)
            upper.append([point(-1,.007),point(1,.007)])
            lower.append([point(-1,-.007),point(1,-.007)])
        _loft(m,a["brass"],upper,(0,0,1))
        _loft(m,a["brass"],lower,(0,0,-1))
        for side in (0,1):
            for j in range(len(upper)-1):
                pts = (upper[j][side],upper[j+1][side],lower[j+1][side],lower[j][side])
                _oriented(m,a["brass"],pts,sub(pts[0],(0,-1.168,3.56)))


def _flank(z, t, side, inset=0):
    w,h = COACH(z)
    bottom = _deck(w,z)[1]-.015
    width = w*(1-.186*t-.045*t*t)-inset
    return side*width, lerp(bottom,h,t), z


def _roof(x, z, offset=0):
    w,h = COACH(z)
    return x,h + .073*(1-clamp(abs(x)/(w*.769))**2) + offset,z


def _headliner(x,z):
    return _roof(x,z,-.040)


def _coachwork(m, a):
    front,back = COACH.z[0],COACH.z[-1]
    lights = ((-3.66,-2.08),(-1.986,-.18),(-.079,1.81))
    for side in (-1,1):
        look = (side,.27,0)
        def wall_grid(start,end,lower,upper,inset=0):
            zs = divisions([start,end,*[z for z in COACH.z if start<z<end]],.18)
            return [[_flank(z,t,side,inset) for t in (lower(z),upper(z))] for z in zs]
        def wall_panel(start,end,lower,upper):
            _loft(m,a["gel"],wall_grid(start,end,lower,upper),look)
            _loft(m,a["seat"],wall_grid(start,end,lower,upper,.050),(-side,-.27,0))
        def bottom(z):
            return .204 + .09*(1-smooth(-3.65,-2.65,z))
        def top(z):
            return .781 - .094*(1-smooth(-3.65,-2.65,z)) - .037*smooth(.90,1.82,z)
        zero,one = lambda z:0,lambda z:1
        last = front
        for start,end in (*lights,(back,back)):
            wall_panel(last,start,zero,one)
            if start == end:
                break
            wall_panel(start,end,zero,bottom)
            wall_panel(start,end,top,one)
            # A cut aperture with a tapered, radiused gasket and set-back transparent pane.
            corners = [(.0,.21),(.016,.052),(.048,0),(.949,0),(.978,.064),(1,.81),
                       (.996,.91),(.971,1),(.083,1),(.056,.95)]
            def pane_point(u,v,inset):
                z = lerp(start,end,u)
                return _flank(z,lerp(bottom(z),top(z),v),side,inset)
            for j in range(len(corners)):
                p,q = corners[j-1],corners[j]
                projections = ((0 if p[0]<.5 else 1) if p[1] not in (0,1) else p[0],
                               p[1] if p[0] in (0,1) else (0 if p[1]<.5 else 1))
                next_proj = ((0 if q[0]<.5 else 1) if q[1] not in (0,1) else q[0],
                             q[1] if q[0] in (0,1) else (0 if q[1]<.5 else 1))
                steps = samples(0,1,1/max(1,int(abs(q[0]-p[0])*(end-start)/.15)))
                rim,lip,inside = [],[],[]
                for t in steps:
                    u,v = _blend(p,q,t)
                    ru,rv = _blend(projections,next_proj,t)
                    aperture = pane_point(u,v,0)
                    rim.append([pane_point(ru,rv,0),aperture])
                    lip.append([aperture,pane_point(.018+.964*u,.075+.85*v,.034)])
                    inside.append([pane_point(ru,rv,.050),pane_point(u,v,.050),
                                   pane_point(.018+.964*u,.075+.85*v,.034)])
                _loft(m,a["gel"],rim,look)
                _loft(m,a["shadow"],lip,look)
                _loft(m,a["piping"],inside,(-side,-.27,0))
            # The polygon is monotone across Z. Each station meets the actual rubber bevel.
            def intercept(u):
                levels = []
                for p,q in zip(corners,corners[1:]+corners[:1]):
                    if min(p[0],q[0])-1e-8 <= u <= max(p[0],q[0])+1e-8 and abs(q[0]-p[0])>1e-7:
                        levels.append(lerp(p[1],q[1],(u-p[0])/(q[0]-p[0])))
                return min(levels),max(levels)
            rows = []
            for u in divisions([x for x,v in corners],.10):
                lo,hi = intercept(u)
                rows.append([pane_point(.018+.964*u,.075+.85*v,.034) for v in (lo,hi)])
            _loft(m,a["glass"],rows,look)
            last = end
        # Side deck moulding, raised handhold over the coachroof flank.
        tube(m,a["boot"],[_flank(z,.094,side,-.004) for z in samples(front,back,.18)],.020,8)
        for start,end in ((-3.27,-1.71),(-.92,.98)):
            def rail(z,up):
                x,y,z = _roof(side*COACH(z)[0]*.619,z)
                return x,y+up,z
            path = [rail(start,.015),rail(start+.045,.069),rail(start+.111,.101)]
            path += [rail(z,.108) for z in samples(start+.17,end-.17,.32)]
            path += [rail(end-.11,.101),rail(end-.045,.069),rail(end,.015)]
            tube(m,a["metal"],path,.025,9)
            for z in (start,end):
                x,y,z = rail(z,.014)
                ellipsoid(m,a["alloy"],(x,y,z),(.047,.016,.074),10,4)
        # One sliding hatch travels forward. The open part remains directly above the ladder.
        for start,end,cut in ((front,.96,0),(.96,back,.515)):
            zs = divisions([start,end,*[z for z in COACH.z if start<z<end]],.21)
            top_rows,under_rows = [],[]
            for z in zs:
                w = COACH(z)[0]*.769
                top_rows.append([_roof(side*lerp(cut,w,t),z) for t in (0,.33,.67,1)])
                under_rows.append([_headliner(side*lerp(cut,w,t),z) for t in (0,.33,.67,1)])
            _loft(m,a["gel"],top_rows,(0,1,0))
            _loft(m,a["seat"],under_rows,(0,-1,0))
            if cut:
                _loft(m,a["oak"],[[r[0],s[0]] for r,s in zip(top_rows,under_rows)],(-side,0,0))
                path = [_roof(side*(cut+.024),z,.015) for z in zs]
                tube(m,a["teak"],path,.029,10)
        for z, facing, gap in ((front,-1,0),(back,1,.515)):
            left = _flank(z,0,side)
            right = _roof(side*COACH(z)[0]*.769,z)
            floor_y = .531 if facing>0 else left[1]
            pts = [(side*gap,floor_y,z),(left[0],floor_y,z),left,right,_roof(side*gap,z)]
            _oriented(m,a["gel"],pts,(0,0,facing))
            _oriented(m,a["oak"],[(x,y,pz-facing*.041) for x,y,pz in pts],(0,0,-facing))
            if facing>0:
                tube(m,a["teak"],[(side*.515,.51,z),(side*.515,1.94,z),_roof(side*.515,z+.0)],.034,12)
                for height in (.81,1.53):
                    m.cyl(a["brass"],(side*.547,height,z+.009),.021,.030,10)
        # Substantial fasciae form a natural dark reveal beneath the saloon windows.
        lining = []
        for z in samples(FORWARD_BULKHEAD-.014,back,.20):
            w = COACH(z)[0]
            lower = _flank(z,0,side,.024)
            lining.append([lower,(side*(w-.10),SALOON_SOLE-.013,z)])
        _loft(m,a["oak"],lining,(-side,0,0))
    # Forward vertical face of the roof opening and parked glazed slide.
    for side in (-1,1):
        tube(m,a["metal"],[_roof(side*.542,z,.026) for z in samples(-.03,1.86,.32)],.016,8)
    for x in (-.494,.494):
        rounded_box(m,a["teak"],(x,2.035,.407),(.068,.073,.96),.022)
    for z in (-.055,.861):
        rounded_box(m,a["teak"],(0,2.036,z),(1.046,.075,.069),.022)
    m.box(a["glass"],(0,2.034,.40),(.952,.031,.87))
    # Both sides of the timber sill read from the cockpit through the companionway.
    rounded_box(m,a["teak"],(0,1.984,.956),(1.045,.077,.080),.020)


def _berth_width(z,y):
    # The bunk lining follows the flared forward sections, then meets the saloon joinery.
    inner_shell = _hull(z,y,1)[0]-.090
    fitted_side = 1.16+.085*clamp((y-SALOON_SOLE)/1.07)
    return min(inner_shell,fitted_side)


def _cabin_sole(m,a):
    def width(z):
        if z < FORWARD_BULKHEAD:
            return _berth_width(z,SALOON_SOLE)+.015
        return COACH(z)[0]-.074
    zs = divisions([BERTH_FORWARD,-5.80,-5.15,-4.47,-3.50,FORWARD_BULKHEAD,
                    -1.47,-.18,.93,2.13],.30)
    outline = [(-width(z),z) for z in zs]+[(width(z),z) for z in reversed(zs)]
    m.prism(a["caulk"],outline,SALOON_SOLE-.063,SALOON_SOLE-.005)
    # Dry-laid cabin sole boards extend under the lockers and right into the forward taper.
    pitch = .127
    for i in range(-11,12):
        rows = []
        for z in zs:
            w = width(z)
            lo,hi = (clamp((i+t)*pitch+margin,-w,w) for t,margin in ((-.5,.0025),(.5,-.0025)))
            row = [(lo,SALOON_SOLE,z),(hi,SALOON_SOLE,z)]
            # A straight, parallel stretch of board needs only its two ends.
            if len(rows)>=2 and all(r[0][0]==lo and r[1][0]==hi for r in rows[-2:]):
                rows[-1] = row
            else:
                rows.append(row)
        _loft(m,a["teak2" if i%5 in (1,4) else "teak"],rows,(0,1,0))


def _fore_cabin(m,a):
    berth_top = SALOON_SOLE+.386
    aft = FORWARD_BULKHEAD+.008
    zs = divisions([BERTH_FORWARD,*FORE_HATCH,COACH.z[0],-3.98,-3.32,aft],.31)

    def sidewall(z,side):
        deck_y = _lines(z)[1]
        top_x = side*_berth_width(z,deck_y)
        ceiling = _deck(top_x,z,-.052)
        return [(side*_berth_width(z,y),y,z) for y in (SALOON_SOLE-.014,berth_top-.053,.766)]+[ceiling]

    def bunk(z):
        # A V insert joins the forward cushion tips. The aft ends leave a proper footwell.
        inner = .012+.334*smooth(-5.43,-3.38,z)
        return inner,_berth_width(z,berth_top)-.014

    for side in (-1,1):
        walls = [sidewall(z,side) for z in zs]
        _loft(m,a["oak"],[r[:2] for r in walls],(-side,.10,0))
        _loft(m,a["seat"],[r[1:] for r in walls],(-side,.10,0))
        trim = []
        for r in walls:
            x,y,z = r[2]
            trim.append([(x,y-.017,z),(x-side*.017,y-.010,z),
                         (x-side*.017,y+.009,z),(x,y+.016,z)])
        _loft(m,a["teak"],trim,(-side,0,0))
        # Foredeck headlining has an actual cut-out and returns to the transparent hatch.
        regions = ((BERTH_FORWARD,FORE_HATCH[0],"deck"),(*FORE_HATCH,"hatch"),
                   (FORE_HATCH[1],COACH.z[0],"deck"),(COACH.z[0],aft,"shoulder"))
        for start,end,section in regions:
            top = []
            for z in divisions([start,end,*[v for v in zs if start<v<end]],.24):
                out = abs(sidewall(z,side)[-1][0])
                inner = .390 if section=="hatch" else (min(out,COACH(z)[0]-.020) if section=="shoulder" else 0)
                top.append([_deck(side*lerp(inner,out,t),z,-.052) for t in (0,.5,1)])
            _loft(m,a["seat"],top,(0,-1,0))
            if section=="hatch":
                reveals = [[row[0],_deck(row[0][0],row[0][2],.062)] for row in top]
                _loft(m,a["oak"],reveals,(-side,0,0))
        for z,facing in zip(FORE_HATCH,(1,-1)):
            edge = [[_deck(side*x,z,level) for level in (-.052,.062)] for x in (0,.195,.390)]
            _loft(m,a["oak"],edge,(0,0,facing))
        # The mattresses sit on closed locker fronts, with piping along the centre edge.
        cushion,front,fiddle = [],[],[]
        for z in divisions([BERTH_FORWARD+.043,-5.43,-4.42,-3.38,-3.035],.28):
            inner,outer = bunk(z)
            crown = .015*clamp((outer-inner)/.65)
            cushion.append([(side*inner,berth_top-.029,z),(side*(inner+.040),berth_top,z),
                            (side*lerp(inner,outer,.49),berth_top+crown,z),(side*outer,berth_top,z)])
            front.append([(side*inner,berth_top-.029,z),(side*inner,berth_top-.107,z)])
            fiddle.append([(side*(inner+.014),berth_top-.103,z),(side*(inner+.014),SALOON_SOLE-.007,z)])
        _loft(m,a["seat"],cushion,(0,1,0))
        _loft(m,a["piping"],front,(-side,0,0))
        _loft(m,a["oak"],fiddle,(-side,0,0))
        z = -3.035
        inner,outer = bunk(z)
        _oriented(m,a["piping"],[front[-1][1],front[-1][0],*cushion[-1][1:],
                                 (side*outer,berth_top-.107,z)],(0,0,1))
        _oriented(m,a["oak"],[(side*inner,SALOON_SOLE-.007,z),(side*inner,berth_top-.107,z),
                              (side*outer,berth_top-.107,z),(side*outer,SALOON_SOLE-.007,z)],(0,0,1))
        _joinery(m,a["seat"],(side*.702,berth_top+.071,-3.47),(.47,.110,.315),.05)

    # The anchor locker bulkhead closes the bow from inside. Its inspection cover faces aft.
    port,starboard = sidewall(BERTH_FORWARD,-1),sidewall(BERTH_FORWARD,1)
    panels = []
    for j,(left,right) in enumerate(zip(port,starboard)):
        middle = _deck(0,BERTH_FORWARD,-.052) if j==len(port)-1 else (0,left[1],BERTH_FORWARD)
        panels.append([left,middle,right])
    _loft(m,a["oak"],panels,(0,0,1))
    _joinery(m,a["teak"],(0,.801,BERTH_FORWARD+.019),(.516,.383,.041),.019)
    ellipsoid(m,a["brass"],(.177,.804,BERTH_FORWARD+.042),(.025,.025,.009),10,5)


def _berth_bulkhead(m,a):
    for side in (-1,1):
        foot = SALOON_SOLE-.010
        jamb_x = side*.432
        for facing in (-1,1):
            z = FORWARD_BULKHEAD+facing*.036
            width = COACH(z)[0]
            outer = [(side*(width-.105),foot,z)]
            outer += [_flank(z,t,side,.063) for t in (0,.42,.77,1)]
            edge_x = outer[-1][0]
            outer[-1] = _headliner(edge_x,z)
            rows = [[(jamb_x,p[1],z),p] for p in outer]
            rows[-1] = [_headliner(jamb_x,z),outer[-1]]
            _loft(m,a["oak"],rows,(0,0,facing))
        lintel = _headliner(jamb_x,FORWARD_BULKHEAD)[1]-.004
        corners = [(-.022,-.030),(.022,-.030),(.022,.018),(.012,.030),(-.012,.030),(-.022,.018)]
        m.prism(a["teak"],[(jamb_x+x,FORWARD_BULKHEAD+.051+z) for x,z in corners],foot,lintel)
    m.profile(a["oak"],[(-.453,lintel-.039),(-.438,lintel-.057),(.438,lintel-.057),
                        (.453,lintel-.039),(.453,lintel+.005),(-.453,lintel+.005)],
              FORWARD_BULKHEAD-.044,FORWARD_BULKHEAD+.044)


def _downlight(m,a,x,z):
    rings = []
    for radius,depth in ((.066,-.002),(.062,.011),(.047,.014)):
        ring = []
        for i in range(12):
            px,pz = x+radius*cos(tau*i/12),z+radius*sin(tau*i/12)
            ring.append((px,_headliner(px,pz)[1]-depth,pz))
        rings.append(ring)
    for outer,inner in zip(rings,rings[1:]):
        for j in range(12):
            _oriented(m,a["brass"],(outer[j-1],outer[j],inner[j],inner[j-1]),(0,-1,0))
    _oriented(m,a["lamp"],rings[-1],(0,-1,0))


def _saloon(m, a):
    _cabin_sole(m,a)
    # Seat, table and cupboard dimensions are all taken off the finished, dry sole.
    seat_y = SALOON_SOLE+.445
    for side in (-1,1):
        m.box(a["caulk"],(side*.943,SALOON_SOLE+.041,-.72),(.482,.084,3.253))
        m.box(a["oak"],(side*.917,SALOON_SOLE+.193,-.72),(.55,.235,3.32))
        for z in (-1.79,-.738,.31):
            _joinery(m,a["seat"],(side*.916,seat_y-.071,z),(.59,.142,.998),.068)
            _joinery(m,a["piping"],(side*1.14,seat_y+.164,z),(.134,.36,.998),.060)
        _joinery(m,a["teak"],(side*1.14,seat_y+.366,-.69),(.18,.073,3.66),.027)
        for z in (-1.44,.37):
            _downlight(m,a,side*.718,z)
    # With the leaf folded to port there is an 80 cm aisle between table and starboard settee.
    table_x = -.400
    table_y = SALOON_SOLE+.743
    underside = table_y-.058
    for z in (-1.22,-.27):
        m.cyl(a["metal"],(table_x,(SALOON_SOLE+underside)/2,z),.038,underside-SALOON_SOLE,14)
        m.cyl(a["alloy"],(table_x,SALOON_SOLE+.010,z),.065,.019,12)
    _joinery(m,a["teak"],(table_x,table_y-.029,-.74),(.431,.058,1.53),.028)
    _joinery(m,a["teak2"],(table_x-.211,table_y-.182,-.74),(.043,.289,1.462),.018)
    # A recessed passage in the forward bulkhead leads to the V-berth.
    _berth_bulkhead(m,a)
    _fore_cabin(m,a)
    # Descending teak treads and slanted stringers remain visible through the hatch.
    for side in (-1,1):
        m.beam(a["oak"],(side*.411,SALOON_SOLE+.005,1.02),(side*.411,COCKPIT_SOLE-.028,2.13),.082,.078)
        tube(m,a["metal"],[(side*.448,SALOON_SOLE+.018,1.043),(side*.448,.669,1.062),
                            (side*.448,.747,1.097),(side*.448,1.183,2.069),
                            (side*.491,1.193,2.099)],.018,10)
    for z,y in COMPANION_TREADS:
        _joinery(m,a["teak"],(0,y-.027,z),(.855,.054,.244),.022)
        for dz in (-.050,.01,.063):
            _oriented(m,a["caulk"],[(x,y+.001,z+dz+v) for x,v in
                                    ((-.367,-.007),(.367,-.007),(.367,.007),(-.367,.007))],(0,1,0))
    # Aft chart locker beside the steps with louvres and a bronze finger pull.
    locker_top = 1.529
    m.box(a["oak"],(.915,(SALOON_SOLE+locker_top)/2,1.39),(.67,locker_top-SALOON_SOLE+.008,.73))
    _joinery(m,a["teak"],(.915,.783,1.775),(.577,1.24,.039),.019)
    for i in range(6):
        m.box(a["caulk"],(.915,1.073+.045*i,1.797),(.405,.016,.014))
    ellipsoid(m,a["brass"],(.729,.70,1.807),(.025,.025,.014),12,6)


def _fore_hatch(m, a):
    z0,z1 = FORE_HATCH
    center_z = (z0+z1)/2
    for side in (-1,1):
        path = [_deck(side*.404,z,.053) for z in samples(z0-.012,z1+.012,.31)]
        tube(m,a["shadow"],path,.047,10)
        tube(m,a["metal"],[(x,y+.038,z) for x,y,z in path],.013,8)
    for z in (z0,z1):
        path = [_deck(x,z,.053) for x in samples(-.409,.409,.29)]
        tube(m,a["shadow"],path,.047,10)
        tube(m,a["metal"],[(x,y+.038,z) for x,y,z in path],.013,8)
    rows = [[_deck(x,z,.060) for x in (-.394,0,.394)] for z in (z0,center_z,z1)]
    _loft(m,a["glass"],rows,(0,1,0))
    for x in (-.247,.247):
        for z in (z0+.017,z1-.072):
            _,y,_ = _deck(x,z,.087)
            if z < center_z:
                tube(m,a["metal"],[(x-.068,y,z),(x+.068,y,z)],.028,12)
            else:
                m.cyl(a["shadow"],(x,y,z),.031,.034,12)
                rounded_box(m,a["alloy"],(x+.032,y+.025,z),(.109,.026,.034),.011)


def _flat_teak(m, a, start, end, width, height):
    zs = divisions([start,end,*[z for z in WELL.z if start<z<end]],.26)
    base = [[(-width(z),height(z),z),(width(z),height(z),z)] for z in zs]
    _loft(m,a["caulk"],base,(0,1,0))
    span = .104
    for i in range(-16,17):
        rows = []
        for z in zs:
            w,y = width(z),height(z)+.008
            xl,xr = clamp((i-.5)*span+.003,-w,w),clamp((i+.5)*span-.003,-w,w)
            rows.append([(xl,y,z),(xr,y,z)])
        _loft(m,a["teak2" if i%4==0 else "teak"],rows,(0,1,0))


def _cockpit(m, a):
    # The sole continues to the lowered center of the transom between the twin wheels.
    aft_y = .38
    outer_z = _hull(STERN,aft_y,1)[2]
    _flat_teak(m,a,2.10,6.87,lambda z:WELL(z)[0],lambda z:.522)
    _flat_teak(m,a,6.87,outer_z,lambda z:lerp(WELL(6.87)[0],1.12,(z-6.87)/(outer_z-6.87)),lambda z:.372)
    m.box(a["teak"],(0,.451,6.862),(2*WELL(6.87)[0],.145,.037))
    for side in (-1,1):
        zs = divisions(WELL.z,.22)
        rows = []
        for z in zs:
            w = WELL(z)[0]
            y = .372 if z>6.87 else .522
            bottom_z = min(z,lerp(6.87,outer_z,clamp((z-6.87)/(STERN-6.87)))) if z>6.87 else z
            rows.append([_deck(side*w,z),(side*w,y,bottom_z)])
        _loft(m,a["gel"],rows,(-side,0,0))
        # Cockpit coaming eases continuously into the quarter decks at both ends.
        coaming = Profile([(1.95,.00,.075),(2.32,.247,.131),(2.68,.315,.152),
                            (4.39,.291,.154),(4.91,.158,.121),(5.16,.00,.074)])
        banks = []
        for z in divisions(coaming.z,.14):
            h,w = coaming(z)
            inner = WELL(z)[0] if z>=2.10 else COACH(z)[0]
            x,y,_ = _deck(side*inner,z)
            banks.append([(x-side*.012,y-.001,z),(x+side*.008,y+h*.68,z),
                          (x+side*w*.36,y+h,z),(x+side*w*.70,y+h+.012,z),
                          (x+side*w,y+h*.74,z),(x+side*(w+.049),y,z)])
        for j in range(5):
            normal = (-side,.25,0) if j<2 else ((side,.35,0) if j>2 else (0,1,0))
            _loft(m,a["gel"],[[r[j],r[j+1]] for r in banks],normal)
        # The bench fronts return to the sole. Three separate sewn squabs leave drainage gaps.
        _joinery(m,a["gel"],(side*1.176,.732,3.741),(.763,.417,2.959),.060)
        for z,length in ((2.785,.882),(3.726,.924),(4.700,.946)):
            _joinery(m,a["piping"],(side*1.177,.963,z),(.756,.073,length),.034)
            _joinery(m,a["seat"],(side*1.177,1.006,z),(.758,.087,length-.013),.040)
            _joinery(m,a["seat"],(side*1.482,1.162,z),(.123,.281,length-.022),.052)
        for z in (2.955,4.489):
            ellipsoid(m,a["metal"],(side*.792,.757,z),(.013,.036,.055),12,6)
        _joinery(m,a["gel"],(side*1.328,.692,6.499),(.61,.328,.650),.082)
        _joinery(m,a["seat"],(side*1.328,.898,6.499),(.619,.115,.674),.055)
    # Stowed folding cockpit table and its two bronze piano hinges.
    for z in (3.09,3.92):
        m.cyl(a["metal"],(0,.795,z),.052,.54,16)
        m.cyl(a["alloy"],(0,.551,z),.098,.037,16)
    _joinery(m,a["teak"],(0,1.082,3.505),(.45,.072,1.504),.032)
    for side in (-1,1):
        _joinery(m,a["teak2"],(side*.231,.984,3.505),(.045,.175,1.466),.020)
        for z in (3.03,3.98):
            tube(m,a["brass"],[(side*.222,1.068,z-.067),(side*.222,1.068,z+.067)],.012,8)
    # Three projecting ladder treads tuck into the starboard swim platform.
    for x in (.47,.813):
        tube(m,a["metal"],[(x,.403,outer_z-.234),(x,.422,outer_z-.128),
                           (x,.409,outer_z-.054),(x,.342,outer_z+.006),(x,-.204,outer_z+.009)],.018,12)
    for y in (.22,.024,-.171):
        tube(m,a["metal"],[(.470,y,outer_z+.008),(.813,y,outer_z+.008)],.020,12)
        _joinery(m,a["teak"],(.642,y+.012,outer_z+.009),(.279,.033,.077),.013)


def _helms(m, a):
    for side in (-1,1):
        x,z = side*1.034,HELM_Z
        # A pair of pedestal castings sweep forward, keeping the passage on centreline open.
        sections = ((.53,.152,.176,-.081),(.59,.174,.165,-.081),
                    (.81,.127,.121,-.106),(1.34,.097,.083,-.232),
                    (1.47,.138,.101,-.248),(1.55,.148,.115,-.255))
        rings = []
        for y,w,d,z_offset in sections:
            outline = [(-.75,-1),(.75,-1),(1,-.60),(1,.60),(.75,1),(-.75,1),(-1,.60),(-1,-.60)]
            rings.append([(x+w*u,y,z+z_offset+d*v) for u,v in outline])
        for (p,q) in zip(rings,rings[1:]):
            for j in range(len(p)):
                outward = sub(p[j],(x,p[j][1],z-.17))
                _oriented(m,a["shadow"],(p[j-1],p[j],q[j],q[j-1]),outward)
        _oriented(m,a["alloy"],rings[-1],(0,1,0))
        tube(m,a["metal"],[(x,1.228,z-.224),(x,1.255,z+.034)],.064,18)
        axis = (0,.218,.976)
        def wheel(u,v,t=0):
            return x+u,1.262+.976*v+axis[1]*t,z+.033-.218*v+axis[2]*t
        radius = .488
        def rim(r,t,count):
            return [wheel(r*cos(tau*j/count),r*sin(tau*j/count),t) for j in range(count)]
        tube(m,a["shadow"],rim(radius,0,44),.0275,10,closed=True)
        tube(m,a["metal"],rim(radius-.010,-.019,40),.012,6,closed=True)
        # Six double stainless spokes and a separate axle-cap. Leather at twelve o'clock.
        tube(m,a["metal"],[wheel(0,0,-.091),wheel(0,0,.043)],.070,22)
        tube(m,a["brass"],[wheel(0,0,.043),wheel(0,0,.054)],.046,18)
        for j in range(6):
            angle = tau*j/6+pi*.5
            for split in (-1,1):
                def at(r,d,t):
                    return wheel(r*cos(angle+d),r*sin(angle+d),t)
                tube(m,a["metal"],[at(.063,split*.102,-.019),at(.268,split*.047,-.034),
                                   at(radius-.011,split*.071,-.009)],.010,6)
        tube(m,a["teak"],[wheel(radius*cos(t),radius*sin(t)) for t in samples(pi*.454,pi*.546,.035)],.030,10)
        # Instrument pod and a recessed, angled chart display.
        cx,cy,cz = x-side*.065,1.626,z-.251
        normal = (0,.63,.777)
        def panel(u,v,d):
            return (cx+u,cy+.777*v+.63*d,cz-.63*v+.777*d)
        outline = [(-.144,-.118),(.140,-.118),(.164,-.094),(.164,.089),(.140,.115),
                   (-.144,.115),(-.164,.092),(-.164,-.094)]
        front = [panel(u,v,0) for u,v in outline]
        rear = [panel(u*.89,v*.91,-.085) for u,v in outline]
        _oriented(m,a["alloy"],front,normal)
        _oriented(m,a["shadow"],rear,mul(normal,-1))
        for j in range(len(front)):
            _oriented(m,a["shadow"],(front[j-1],front[j],rear[j],rear[j-1]),sub(front[j],(cx,cy,cz)))
        _oriented(m,a["dial"],[panel(u,v,.0035) for u,v in ((-.139,-.075),(.095,-.075),(.095,.087),(-.139,.087))],normal)
        chart = [panel(u,v,.005) for u,v in ((-.117,-.061),(-.081,-.034),(-.078,.014),(-.051,.023),
                                               (-.042,.052),(.017,.065),(.032,.086))]
        tube(m,a["piping"],chart,.0035,6)
        for v in (-.039,0,.038,.074):
            ellipsoid(m,a["piping"],panel(.129,v,.009),(.009,.007,.007),8,4)
        tube(m,a["metal"],[(x-side*.204,1.473,z-.25),(x-side*.207,1.725,z-.30),
                           (x-side*.180,1.775,z-.30),(x+side*.206,1.775,z-.30),
                           (x+side*.231,1.721,z-.30),(x+side*.210,1.468,z-.249)],.014,10)
        ellipsoid(m,a["shadow"],(x+side*.129,1.532,z-.084),(.079,.027,.077),16,6)
        ellipsoid(m,a["glass"],(x+side*.129,1.555,z-.084),(.066,.054,.064),16,7)
        if side>0:
            tube(m,a["metal"],[(x+.107,1.021,z-.18),(x+.168,1.021,z-.18),
                               (x+.174,1.153,z-.131)],.018,10)
            ellipsoid(m,a["shadow"],(x+.174,1.162,z-.130),(.027,.039,.028),12,6)


def _lathe(m, mat, center, profile, segments=18, caps=(True,True)):
    x,y,z = center
    rings = [[(x+r*cos(tau*j/segments),y+h,z+r*sin(tau*j/segments)) for j in range(segments)]
             for h,r in profile]
    for i,(before,after) in enumerate(zip(rings,rings[1:])):
        dh,dr = profile[i+1][0]-profile[i][0],profile[i+1][1]-profile[i][1]
        for j in range(segments):
            k = (j+1)%segments
            ns = [unit((dh*cos(tau*p/segments),-dr,dh*sin(tau*p/segments))) for p in (j,j,k,k)]
            m._face(mat,(before[j],after[j],after[k],before[k]),normals=ns)
    for cap,(i,up) in zip(caps,((0,-1),(-1,1))):
        if not cap:
            continue
        middle = (x,y+profile[i][0],z)
        for j in range(segments):
            _oriented(m,mat,(middle,rings[i][j-1],rings[i][j]),(0,up,0))


def _winch(m, a, x, y, z, rope, scale=1, handle=False):
    def profile(mat,levels,cap_top=False):
        _lathe(m,a[mat],(x,y,z),[(h*scale,r*scale) for h,r in levels],18,(False,cap_top))
    profile("shadow",[(0,.149),(.020,.150),(.036,.131),(.047,.105)])
    profile("metal",[(.034,.136),(.051,.139),(.068,.119),(.088,.103),(.126,.096),
                     (.154,.099),(.188,.116),(.199,.142),(.216,.138)])
    profile("alloy",[(.212,.141),(.224,.139),(.234,.102),(.240,.104),(.246,.133),(.259,.131)])
    profile("metal",[(.257,.116),(.266,.105),(.273,.060)],True)
    m.cyl(a["shadow"],(x,y+.273*scale,z),.039*scale,.007*scale,8)
    # Three turns wound up the taper, followed by the self-tailing jaw and stripper.
    coil = []
    for j in range(43):
        t = j/42
        ang = -pi*.5+tau*2.83*t
        radius = (.109-.005*sin(pi*t))*scale
        coil.append((x+radius*cos(ang),y+(.078+.095*t)*scale,z+radius*sin(ang)))
    tube(m,rope,coil,.009*scale,6)
    hook = [(-.115,.188,-.040),(-.135,.233,-.041),(-.110,.256,-.050),(-.084,.260,-.037)]
    tube(m,a["metal"],[(x+dx*scale,y+dy*scale,z+dz*scale) for dx,dy,dz in hook],.012*scale,9)
    if handle:
        tube(m,a["alloy"],[(x,y+.256*scale,z),(x,y+.307*scale,z),(x-.054*scale,y+.324*scale,z),
                            (x-.218*scale,y+.323*scale,z+.051)],.016*scale,10)
        tube(m,a["shadow"],[(x-.220*scale,y+.323*scale,z+.051),(x-.220*scale,y+.423*scale,z+.051)],.021*scale,12)
    return coil[0],coil[-1]


def _eye(m, a, point, radius=.063):
    x,y,z = point
    ellipsoid(m,a["metal"],(x,y,z),(radius*.82,.019,radius*1.16),14,5)
    tube(m,a["metal"],[(x-radius*.55,y,z),(x-radius*.53,y+radius*.51,z),
                        (x-radius*.29,y+radius*.84,z),(x+radius*.29,y+radius*.84,z),
                        (x+radius*.53,y+radius*.51,z),(x+radius*.55,y,z)],radius*.16,8)


def _cleat(m, a, x, z):
    x,y,z = _deck(x,z,.026)
    rounded_box(m,a["metal"],(x,y,z),(.096,.028,.242),.014)
    for dz in (-.068,.068):
        tube(m,a["metal"],[(x,y+.009,z+dz),(x,y+.091,z+dz*1.22)],.023,10)
    tube(m,a["metal"],[(x,y+.105,z-.161),(x,y+.091,z-.124),(x,y+.087,z-.063),
                       (x,y+.087,z+.063),(x,y+.091,z+.124),(x,y+.105,z+.161)],.021,12)


def _guardrails(m, a):
    def rail(z,side,h):
        w,_,_ = _lines(z)
        x,y,z = _deck(side*max(.015,w-.108),z,.015)
        return x+side*.059*h/.63,y+h,z
    stations = (-6.25,-4.41,-2.31,-.23,1.84,3.98,5.92)
    for side in (-1,1):
        for z in (*stations,-7.13,7.40):
            x,y,z = rail(z,side,.0)
            ellipsoid(m,a["metal"],(x,y+.006,z),(.055,.016,.072),10,4)
            tube(m,a["alloy"],[(x,y,z),rail(z,side,.083)],.031,10)
            tube(m,a["metal"],[rail(z,side,.059),rail(z,side,.632)],.016,10)
            ellipsoid(m,a["metal"],rail(z,side,.63),(.022,.021,.022),8,4)
        for h in (.327,.625):
            path = []
            for za,zb in zip(stations,stations[1:]):
                for j in range(4):
                    t = j/4
                    p = _blend(rail(za,side,h),rail(zb,side,h),t)
                    path.append((p[0],p[1]-.028*sin(pi*t),p[2]))
            tube(m,a["metal"],[*path,rail(stations[-1],side,h)],.0085,6)
        for h in (.332,.626):
            path = [rail(z,side,h) for z in samples(-6.25,-7.54,.22)]
            path.extend([(side*.15,1.95-(.626-h),-7.73),(side*.071,1.965-(.626-h),-7.796),
                         (0,1.967-(.626-h),-7.81)])
            tube(m,a["metal"],path,.020 if h>.5 else .015,10)
            path = [rail(z,side,h) for z in samples(5.92,7.36,.24)]
            _,y,_ = path[-1]
            path.extend([(side*1.875,y+.01,7.504),(side*1.775,y+.016,7.614),
                         (side*1.525,y+.02,7.659),(side*1.282,y+.018,7.654)])
            tube(m,a["metal"],path,.021 if h>.5 else .016,10)
        tube(m,a["metal"],[(side*1.282,_deck(side*1.282,7.655)[1],7.654),
                            (side*1.282,y+.018,7.654)],.018,10)
        for z in (-6.19,-.12,6.91):
            _cleat(m,a,side*(_lines(z)[0]-.219),z)
        lx,ly,lz = rail(-7.115,side,.487)
        tube(m,a["metal"],[(lx-side*.040,ly+.121,lz),(lx-side*.040,ly+.025,lz)],.013,8)
        ellipsoid(m,a["shadow"],(lx,ly,lz),(.057,.062,.105),16,7)
        ellipsoid(m,a["green" if side>0 else "red"],(lx+side*.025,ly,lz-.021),(.041,.045,.080),16,8)
        ellipsoid(m,a["metal"],(lx,ly+.048,lz),(.063,.015,.109),14,6)
    p = (1.62,1.55,7.665)
    ellipsoid(m,a["shadow"],p,(.091,.066,.044),14,7)
    ellipsoid(m,a["lamp"],add(p,(0,.002,.025)),(.070,.048,.027),14,7)
    # Retrievable horseshoe lifebuoy lashed to the aft rail.
    loop = [(-1.60+.183*cos(t),1.481+.191*sin(t),7.685) for t in samples(-.24*pi,1.24*pi,.155)]
    tube(m,a["mainpatch"],loop,.067,10)
    for t in (.15*pi,.85*pi):
        path = [(-1.60+.183*cos(s),1.481+.191*sin(s),7.685) for s in samples(t-.10,t+.10,.041)]
        tube(m,a["run"],path,.069,10)
    tube(m,a["run"],[loop[-1],(-1.64,1.295,7.681),(-1.54,1.296,7.682),loop[0]],.009,8)


MAIN_CHORD = Profile([(0,6.53),(.12,6.32),(.265,5.91),(.42,5.31),(.59,4.41),
                      (.748,3.32),(.876,2.24),(.961,1.37),(1,.67)])
MAIN_SEAMS = (.088,.192,.316,.456,.600,.743,.864,.946)
JIB_SEAMS = (.112,.251,.409,.566,.712,.846,.948)
MAST_FOOT,MAST_HEAD = 1.94,20.45
JIB_TACK = (0,1.640,-7.53)


def _mast_z(y):
    return -1.545+.0327*(y-MAST_FOOT)


def _jib_head():
    return 0,18.879,_mast_z(18.879)-.109


def _cloth(main,u,v):
    # The warp of the panel layout fans cross-cuts towards the loaded jib clew.
    h = v + (.038 if main else .195)*sin(pi*v)*(.43-u)
    if main:
        y = lerp(3.355,20.209,h)
        lead_x = 0
        lead_z = _mast_z(y)+lerp(.169,.100,h)
        chord = MAIN_CHORD(h)[0]
        angle = (.264+.219*h**1.25+.039*sin(pi*h))
        fullness = .044+.111*max(0,sin(pi*h))**.61
        lift = (.259*(1-h)-.11*h)*u
        lift += .083*sin(pi*u)*exp(-h*12)
    else:
        lead_x,y,lead_z = _blend(JIB_TACK,_jib_head(),h)
        lead_x += .149*sin(pi*h)
        lead_z += .055*sin(pi*h)
        chord = .087+6.710*(1-h)**1.11
        angle = .240+.264*h+.035*sin(pi*h)
        fullness = .106+.074*max(0,sin(pi*h))**.71
        lift = (1.092*(1-h)-.053*h)*u - .058*sin(pi*u)*(1-h)
    # Section camber peaks ahead of mid-chord and fairs to both bolt ropes.
    camber = chord*fullness*4*u*(1-u)*(1+.40*(.5-u))
    return (lead_x+chord*u*sin(angle)+camber*cos(angle),y+lift,
            lead_z+chord*u*cos(angle)-camber*sin(angle))


@lru_cache(maxsize=24000)
def _cloth_frame(main,u,v):
    point = _cloth(main,u,v)
    du = sub(_cloth(main,min(1,u+.0003),v),_cloth(main,max(0,u-.0003),v))
    dv = sub(_cloth(main,u,min(1,v+.0003)),_cloth(main,u,max(0,v-.0003)))
    return point,unit(cross(dv,du))


def _skin(main,u,v,side,offset):
    center,normal = _cloth_frame(main,u,v)
    return add(center,mul(normal,side*offset)),mul(normal,side)


def _cloth_face(m,mat,main,uv,side,offset):
    points,ns = zip(*[_skin(main,u,v,side,offset) for u,v in uv])
    _oriented(m,mat,points,ns[0],ns)


def _cloth_patch(m,mat,main,triangle,offset):
    # Sample the patch on the cut sail itself so that it follows the belly on both tacks.
    n = 9
    a,b,c = triangle
    def at(i,j):
        return tuple(a[k]+(b[k]-a[k])*i/n+(c[k]-a[k])*j/n for k in (0,1))
    for i in range(n):
        for j in range(n-i):
            for side in (-1,1):
                _cloth_face(m,mat,main,[at(i,j),at(i+1,j),at(i,j+1)],side,offset)
                if i+j<n-1:
                    _cloth_face(m,mat,main,[at(i+1,j),at(i+1,j+1),at(i,j+1)],side,offset)


def _edge_eye(m, a, main, u, v, radius):
    center,normal = _cloth_frame(main,u,v)
    du = unit(sub(_cloth(main,min(1,u+.001),v),_cloth(main,max(0,u-.001),v)))
    dv = unit(cross(du,normal))
    for side in (-1,1):
        p = add(center,mul(normal,side*.018))
        path = [add(p,add(mul(du,radius*cos(tau*j/14)),mul(dv,radius*sin(tau*j/14)))) for j in range(14)]
        tube(m,a["brass"],path,radius*.21,6,closed=True)


def _sailmark(m, a):
    # The Serein loft mark is a low sun above two curling Pacific swells.
    for side in (-1,1):
        center = (.404,.709)
        for i in range(28):
            angles = (tau*i/28,tau*(i+1)/28)
            arc = [(center[0]+.061*cos(t),center[1]+.0107*sin(t)) for t in angles]
            _cloth_face(m,a["jib"],True,[center,*arc],side,.017)
        for layer in (0,1):
            rows = []
            for j in range(25):
                t = j/24
                u = .240+.375*t
                v = .683-.013*layer + .006*sin(t*tau-.52) + .002*t
                half = (.0035 if layer==0 else .0027)*(.15+.85*sin(pi*t)**.52)
                rows.append(((u,v-half),(u,v+half)))
            for r,s in zip(rows,rows[1:]):
                _cloth_face(m,a["jib"],True,[*r,s[1],s[0]],side,.017)


def _sail(m, a, main):
    seams = MAIN_SEAMS if main else JIB_SEAMS
    keys = [0,.0036,.9945,1]
    for v in seams:
        keys += [v-.00113,v+.00113]
    battens = ((.316,.614),(.456,.50),(.600,.408),(.743,.225),(.864,.10),(.946,.045)) if main else ()
    for v,u in battens:
        keys += [v+.00255,v+.0059]
    us = divisions([0,.007,.985,1,*[u for _,u in battens]],.053)
    vs = divisions(keys,.050)
    for i in range(len(vs)-1):
        v0,v1 = vs[i:i+2]
        v = (v0+v1)/2
        band = sum(v>s for s in seams)
        sewn = any(abs(v-w)<.00115 for w in seams)
        for u0,u1 in zip(us,us[1:]):
            u = (u0+u1)/2
            edge = v<.0036 or v>.9945 or u<.007 or u>.985
            pocket = any(w+.00254 <= v <= w+.00591 and u>=limit for w,limit in battens)
            if main:
                mat = "mainpatch" if pocket else ("mainseam" if sewn or edge else ("main2" if band in (2,4,7) else "main"))
            else:
                mat = "jibseam" if sewn or edge else ("jib2" if band in (1,4,6) else "jib")
            uv = ((u0,v0),(u0,v1),(u1,v1),(u1,v0))
            for side in (-1,1):
                _cloth_face(m,a[mat],main,uv,side,.0058)
    # Face skins have distinct positions. The sewn hem closes their entire perimeter.
    border = [(0,v) for v in vs]+[(u,1) for u in us[1:]]+[(1,v) for v in reversed(vs[:-1])]
    border += [(u,0) for u in reversed(us[1:-1])]
    hem = a["mainseam" if main else "jibseam"]
    for p,q in zip(border,border[1:]+border[:1]):
        lo,_ = _skin(main,*p,-1,.0058)
        hi,n = _skin(main,*p,1,.0058)
        next_hi,_ = _skin(main,*q,1,.0058)
        next_lo,_ = _skin(main,*q,-1,.0058)
        _oriented(m,hem,(lo,hi,next_hi,next_lo),cross(sub(next_hi,hi),n))
    # Fabric bolt rope and the rolled leech give the sail a legible edge when seen obliquely.
    tube(m,hem,[_cloth(main,0,v) for v in samples(0,1,.054)],.021 if main else .017,8)
    tube(m,hem,[_cloth(main,1,v) for v in samples(0,1,.043)],.016 if main else .012,7)
    tube(m,hem,[_cloth(main,u,0) for u in samples(0,1,.057)],.018,8)
    strong = a["mainpatch" if main else "jib2"]
    inset = a["mainseam" if main else "jibseam"]
    _cloth_patch(m,strong,main,((.003,.003),(.235,.003),(.004,.095)),.014)
    _cloth_patch(m,strong,main,((.995,.002),(.542,.003),(.991,.123)),.014)
    _cloth_patch(m,inset,main,((.993,.003),(.828,.005),(.990,.059)),.021)
    _cloth_patch(m,strong,main,((.009,.993),(.71,.991),(.012,.930)),.013)
    for u,v,r in ((.979,.008,.047),(.017,.010,.047),(.046,.988,.037)):
        _edge_eye(m,a,main,u,v,r)
    if main:
        _sailmark(m,a)
        for v in (.088,.192):
            for u in (.014,.983):
                _edge_eye(m,a,main,u,v+.006,.032)
    # Three short streaming yarns, laid onto the leeward side and then lifted by the breeze.
    for v in (.245,.518,.79):
        start,n = _cloth_frame(main,.192,v)
        end,n2 = _cloth_frame(main,.274,v-.006)
        tube(m,a["sheet" if main else "mainseam"],
             [add(start,mul(n,.013)),add(_blend(start,end,.51),mul(n,.043)),add(end,mul(n2,.069))],.006,6)


def _spar(m, mat, sections):
    # Sections are centre, half axis across, half axis deep. Endpoint caps share the rail.
    axis = unit(sub(sections[-1][0],sections[0][0]))
    right = (1,0,0) if abs(axis[1])>.8 else unit(cross((0,1,0),axis))
    right = unit(sub(right,mul(axis,dot(axis,right))))
    deep = unit(cross(axis,right))
    rings = []
    for center,rx,ry in sections:
        ring = []
        for j in range(18):
            t = tau*j/18
            normal = unit(add(mul(right,cos(t)/rx),mul(deep,sin(t)/ry)))
            point = add(center,add(mul(right,rx*cos(t)),mul(deep,ry*sin(t))))
            ring.append((point,normal))
        rings.append(ring)
    for before,after in zip(rings,rings[1:]):
        for j in range(18):
            points,ns = zip(before[j-1],before[j],after[j],after[j-1])
            _oriented(m,mat,points,ns[0],ns)
    for idx,normal in ((0,mul(axis,-1)),(-1,axis)):
        _oriented(m,mat,[point for point,_ in rings[idx]],normal)


def _rig(m, a):
    sections = [((0,y,_mast_z(y)),w,d) for y,w,d in
                ((MAST_FOOT,.096,.166),(3.58,.108,.174),(8.85,.109,.166),
                 (14.03,.095,.145),(18.89,.073,.110),(MAST_HEAD,.063,.092))]
    _spar(m,a["alloy"],sections)
    ellipsoid(m,a["shadow"],(0,MAST_FOOT+.013,_mast_z(MAST_FOOT)),(.146,.047,.224),20,7)
    for side in (-1,1):
        for dz in (-.163,.163):
            m.cyl(a["metal"],(side*.078,MAST_FOOT+.047,_mast_z(MAST_FOOT)+dz),.015,.022,8)
    # Aft track, main halyard block and physical headboard under the masthead.
    tube(m,a["metal"],[(0,y,_mast_z(y)+lerp(.167,.092,(y-MAST_FOOT)/(MAST_HEAD-MAST_FOOT)))
                        for y in samples(MAST_FOOT+.08,MAST_HEAD,.91)],.023,9)
    head = _cloth(True,0,1)
    tube(m,a["run"],[head,(0,20.39,_mast_z(20.39)+.100),(0,20.408,_mast_z(20.39)+.055)],.012,8)
    ellipsoid(m,a["metal"],(0,20.410,_mast_z(20.410)),(.085,.047,.114),18,6)
    tube(m,a["metal"],[(0,20.438,_mast_z(MAST_HEAD)),(0,20.767,_mast_z(MAST_HEAD))],.014,10)
    ellipsoid(m,a["lamp"],(0,20.525,_mast_z(MAST_HEAD)),(.034,.060,.034),12,6)
    pennant = [(0,20.748,_mast_z(MAST_HEAD)),(.045,20.628,_mast_z(MAST_HEAD)+.031),
               (.181,20.680,_mast_z(MAST_HEAD)+.412),(.254,20.693,_mast_z(MAST_HEAD)+.502),
               (.135,20.721,_mast_z(MAST_HEAD)+.260)]
    m._face(a["sheet"],pennant)
    m._face(a["sheet"],[(x-.004,y,z) for x,y,z in reversed(pennant)])
    for side in (-1,1):
        chain = _deck(side*2.013,-.696,.032)
        _eye(m,a,chain,.107)
        tips = []
        for y,span,rake in ((8.81,1.57,.385),(14.03,1.058,.309)):
            base = (side*.073,y,_mast_z(y))
            tip = (side*span,y+.130,_mast_z(y)+rake)
            _spar(m,a["alloy"],[(base,.092,.041),(_blend(base,tip,.65),.058,.026),(tip,.032,.016)])
            ellipsoid(m,a["metal"],tip,(.041,.034,.054),12,6)
            tips.append(tip)
        cap = (side*.061,19.65,_mast_z(19.65)+.016)
        for i,target in enumerate((tips[0],(side*.087,8.82,_mast_z(8.82)))):
            lower = add(chain,(0,.059,i*.108))
            mid = _blend(lower,target,.052)
            tube(m,a["metal"],[lower,_blend(lower,target,.015)],.017,10)
            tube(m,a["alloy"],[_blend(lower,target,.014),mid],.024,12)
            tube(m,a["metal"],[mid,target],.012,8)
        tube(m,a["metal"],[tips[0],tips[1],cap],.012,8)
        tube(m,a["metal"],[tips[0],(side*.086,14.018,_mast_z(14.018))],.009,7)
        # A split backstay clears the main leech and the open transom gate.
        back = _deck(side*1.713,7.181,.037)
        _eye(m,a,back,.071)
        split = (0,8.273,4.552)
        socket = _blend(back,split,.069)
        tube(m,a["alloy"],[add(back,(0,.034,0)),socket],.027,12)
        tube(m,a["metal"],[socket,split],.012,8)
    tube(m,a["metal"],[(0,8.273,4.552),(0,20.388,_mast_z(20.388)+.076)],.013,8)
    move = _cloth(True,0,0)
    clew = _cloth(True,1,0)
    gooseneck = (0,move[1]-.134,_mast_z(move[1])+.133)
    boom_end = add(clew,(.051,-.131,.185))
    _spar(m,a["alloy"],[(gooseneck,.071,.122),(_blend(gooseneck,boom_end,.065),.092,.147),
                         (_blend(gooseneck,boom_end,.72),.090,.135),(boom_end,.071,.105)])
    tube(m,a["metal"],[(0,move[1]-.122,_mast_z(move[1])+.046),gooseneck],.074,14)
    for angle in (.18,.64,.982):
        center = _blend(gooseneck,boom_end,angle)
        ellipsoid(m,a["metal"],center,(.098,.148,.080),14,7)
    tube(m,a["run"],[clew,add(clew,(.037,-.039,.094)),boom_end],.013,9)
    vang_low = (0,2.140,_mast_z(2.140)+.179)
    vang_up = add(_blend(gooseneck,boom_end,.315),(0,-.116,0))
    v_mid = _blend(vang_low,vang_up,.57)
    tube(m,a["alloy"],[vang_low,v_mid],.048,14)
    tube(m,a["metal"],[v_mid,vang_up],.028,12)
    _foredeck_gear(m,a)
    # The jib follows the sagging headstay, with the exposed upper swivel and lower furler.
    head = _jib_head()
    tube(m,a["metal"],[head,(0,19.025,_mast_z(19.025)-.100)],.018,9)
    for point in (head,JIB_TACK):
        ellipsoid(m,a["alloy"],point,(.043,.061,.041),14,7)
    _sheets(m,a,gooseneck,boom_end)


def _foredeck_gear(m, a):
    # Stem fitting, furling drum, anchor roller and the few exposed links to the gypsy.
    x,y,z = _deck(0,-7.52,.04)
    m.prism(a["metal"],[(-.101,-7.62),(-.116,-7.37),(-.078,-7.25),(.078,-7.25),
                        (.116,-7.37),(.101,-7.62)],y-.033,y+.008)
    tube(m,a["metal"],[(0,y,-7.52),(0,1.632,-7.53)],.022,10)
    _lathe(m,a["alloy"],(0,1.454,-7.53),[(0,.069),(.024,.100),(.047,.100),
                               (.061,.069),(.111,.069),(.126,.096),(.151,.091)],18)
    for z in (-7.81,-7.60):
        tube(m,a["metal"],[(-.060,1.397,z),(.060,1.397,z)],.038,12)
    for side in (-1,1):
        m.beam(a["metal"],(side*.071,1.38,-7.84),(side*.071,1.39,-7.49),.033,.070)
    tube(m,a["metal"],[(0,1.394,-7.43),(0,1.425,-7.734),(0,1.330,-7.849),(0,.987,-7.884)],.032,12)
    # Bifurcated plough flukes follow the stem's rake.
    for side in (-1,1):
        points = [(0,1.103,-7.855),(side*.129,1.133,-7.810),(side*.215,1.181,-7.654),
                  (side*.132,.990,-7.732),(0,.923,-7.883)]
        for i,j,k in ((0,1,4),(1,3,4),(1,2,3)):
            face = [points[t] for t in (i,j,k)]
            _oriented(m,a["metal"],face,(side,0,0))
            _oriented(m,a["metal"],[(x-side*.012,y,z) for x,y,z in face],(-side,0,0))
    for key,x,r in (("shadow",.18,.096),("metal",.18,.081),("alloy",-.082,.087)):
        y = _deck(x,-6.715)[1]
        shift = .067 if key=="metal" else 0
        _lathe(m,a[key],(x,y+.018+shift,-6.715),[(0,r),(.020,r*1.08),(.068,r*.87),(.096,r*.74)],16)
    for i in range(13):
        z = -6.781-i*.046
        x,y,_ = _deck(.156*(1-i/12),z,.035)
        path = []
        for j in range(10):
            t = tau*j/10
            span = .016*cos(t)
            path.append((x+(span if i%2==0 else .44*span),y+(.35*span if i%2==0 else span),
                         z+.030*sin(t)))
        tube(m,a["metal"],path,.005,6,closed=True)


def _block(m, a, point, size=1):
    x,y,z = point
    for side in (-1,1):
        ellipsoid(m,a["alloy"],(x+side*.031*size,y,z),(.011*size,.064*size,.043*size),10,5)
        ellipsoid(m,a["metal"],(x+side*.041*size,y-.01*size,z),(.005*size,.012*size,.012*size),8,3)
    tube(m,a["shadow"],[(x-.025*size,y-.013*size,z),(x+.025*size,y-.013*size,z)],.035*size,16)


def _tail(m, a, rope, start, x, z, y, coil=False):
    # The free end travels away from the loaded turns. One primary has a flaked tail.
    if not coil:
        tube(m,rope,[start,(x+.098,y+.144,z+.135),(x+.080,y+.067,z+.226),
                     (x+.023,y+.024,z+.322),(x-.061,y+.015,z+.419)],.0085,7)
        return
    path = [start,(x+.079,y+.129,z+.140),(x+.103,y+.050,z+.233),(x+.147,y+.020,z+.376)]
    for j in range(59):
        t = j/58
        theta = tau*3.58*t
        path.append((x+.016+(.137-.066*t)*cos(theta),y+.015+.010*t,
                     z+.381+(.211-.088*t)*sin(theta)))
    tube(m,rope,path,.009,7)


def _sheets(m, a, gooseneck, boom_end):
    clew = _cloth(False,.995,.005)
    trim = {}
    for side in (-1,1):
        # Jib car on a slotted deck track and a working, self-tailing primary aft.
        z,wx = 4.12,side*1.948
        y = _deck(wx,z,.027)[1]
        start,finish = _winch(m,a,wx,y,z,a["sheet"])
        _tail(m,a,a["sheet"],finish,wx,z,y,coil=side<0)
        cx,cz = side*1.820,1.013
        for rail_x in (cx-.024,cx+.024):
            tube(m,a["alloy"],[_deck(rail_x,t,.045) for t in samples(.328,1.68,.22)],.014,8)
        for at in (.39,.60,.81,1.22,1.43,1.64):
            _,floor,_ = _deck(cx,at,.031)
            m.cyl(a["metal"],(cx,floor,at),.025,.018,10)
        cy = _deck(cx,cz,.113)[1]
        rounded_box(m,a["alloy"],(cx,cy-.065,cz),(.095,.057,.168),.024)
        _block(m,a,(cx,cy,cz),.93)
        lead = (cx,cy+.031,cz)
        if side>0:
            tube(m,a["sheet"],[clew,lead,(cx+.023,cy+.007,cz+.059),start],.011,9)
        else:
            foot = [(1.275,2.362,-1.460),(.619,2.067,-1.934),(.142,2.012,-1.987),
                    (-.412,2.025,-1.766),(-1.319,1.735,-.795)]
            tube(m,a["sheet"],[clew,*foot,lead,(cx-.012,cy+.008,cz+.058),start],.009,8)
        # Halyards exit the mast at its partners, cross a sheave, then enter labelled clutches.
        x,z = side*.819,1.46
        ry = _roof(x,z,.026)[1]
        cabin_start,cabin_end = _winch(m,a,x,ry,z,a["run"],.78,handle=side<0)
        # Stow the tail inward on the same roof shoulder.
        tube(m,a["run"],[cabin_end,(x+side*.055,ry+.107,z+.110),(x+side*.025,ry+.025,z+.213),
                         (x-side*.075,ry+.016,z+.315),(x-side*.111,ry+.015,z+.309)],.007,7)
        for i in range(2):
            cx = side*(.676+i*.096)
            base_y = _roof(cx,.748,.019)[1]
            rounded_box(m,a["alloy"],(cx,base_y+.025,.748),(.074,.056,.209),.021)
            rounded_box(m,a["shadow"],(cx,base_y+.065,.772),(.051,.035,.153),.016)
            sy = _roof(cx,-.876,.043)[1]
            p = (cx,sy,-.876+i*.105)
            _block(m,a,p,.66)
            rope = a["run"] if i else a["sheet"]
            course = [(side*(.097+i*.011),2.80+i*.23,_mast_z(2.8)+.052+i*.034),
                      (side*(.110+i*.034),2.117,_mast_z(2.117)+.082+i*.054),p,
                      (cx,base_y+.042,.601),(cx,base_y+.033,.836)]
            if i:
                course.append(cabin_start)
            else:
                course.extend([(cx,base_y+.025,1.002),(cx-side*.053,base_y+.012,1.122)])
            tube(m,rope,course,.0075,7)
        # End-boom mainsheet bridle articulated at the blocks, led back to the starboard helm.
        p = _deck(side*1.733,5.057,.039)
        _eye(m,a,p,.073)
        apex = (.392,1.55,5.061)
        tube(m,a["run"],[add(p,(0,.054,0)),apex],.015,9)
        x,z = side*1.908,5.857
        wy = _deck(x,z,.026)[1]
        s,e = _winch(m,a,x,wy,z,a["run"],.88)
        trim[side] = s
        _tail(m,a,a["run"],e,x,z,wy)
    upper = add(_blend(gooseneck,boom_end,.867),(0,-.179,0))
    low = (.392,1.671,5.061)
    _block(m,a,upper,1.2)
    _block(m,a,low,1.22)
    tube(m,a["metal"],[(.392,1.541,5.061),(.392,1.641,5.061)],.022,10)
    falls = [add(upper,(-.031,0,-.032)),add(low,(-.032,0,-.032)),add(low,(0,-.032,.013)),
             add(upper,(0,.020,.023)),add(upper,(.043,.005,.052)),add(low,(.042,0,.052))]
    tube(m,a["run"],falls,.012,9)
    turning = _deck(1.775,5.175,.113)
    _block(m,a,turning,.91)
    tube(m,a["run"],[falls[-1],add(turning,(0,.010,0)),trim[1]],.011,8)


def build(m):
    a = _materials(m)
    _hull_body(m,a)
    _appendages(m,a)
    _decking(m,a)
    _coachwork(m,a)
    _saloon(m,a)
    _fore_hatch(m,a)
    _cockpit(m,a)
    _helms(m,a)
    _guardrails(m,a)
    _sail(m,a,True)
    _sail(m,a,False)
    _rig(m,a)
