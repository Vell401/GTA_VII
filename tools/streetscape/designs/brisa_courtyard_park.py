"""Brisa. A coast live oak shades a reading bench above two dry garden beds."""
from math import atan2, cos, degrees, dist, hypot, pi, sin, tau
from pathlib import Path
from random import Random

from architecture.geometry import cross, normalized, polygon, subtract


TITLE = "Дворовый сквер Brisa"
CATEGORY = "Парки и скверы"
PAVING = .024
SOIL = .161
OAK = (-3.90, -3.85)
MANZANITA = (5.35, 4.65)
BATH = (3.40, 1.67)
BENCH = (-2.0, -1.37)
OAK_SPRAY = Path("assets/landscape/live_oak_bough.png")

# glTF spot lamps look along local -Z. Aim the shielded lens out from the
# leading timber slat and down to a pool of light about a metre in front.
BEAM_PITCH = atan2(-.49,-1)
LIGHTS = [({"name": "Brisa seat downlight", "translation": (BENCH[0],.387,BENCH[1]+.288),
            "rotation": (sin(BEAM_PITCH/2),0,0,cos(BEAM_PITCH/2))},
           {"type": "spot", "color": (1,.725,.46), "intensity": .35, "range": 3.2,
            "spot": {"innerConeAngle": .32, "outerConeAngle": 1.10}})]

# Clockwise as viewed from below (+X to +Z). Catmull-Rom interpolation
# keeps the low seat-side curve and the generous clear approach to the bowl.
NORTH = ((-8.28, -3.48), (-7.54, -5.84), (-4.2, -6.32), (.7, -6.37),
         (5.15, -6.29), (7.99, -5.89), (7.46, -4.25), (4.72, -3.34),
         (1.45, -2.57), (-1.92, -2.23), (-4.47, -1.56), (-6.77, -.25),
         (-8.05, -.49))
SOUTH = ((-8.02, 4.57), (-5.85, 3.74), (-2.18, 2.67), (.30, 2.18),
         (2.31, 1.34), (4.08, .74), (6.48, .50), (8.02, 1.60),
         (8.13, 4.81), (7.58, 6.18), (4.24, 6.32), (.38, 6.32),
         (-4.65, 6.30), (-7.68, 6.02))


def _curve(points, cuts=3):
    outline = []
    for i, b in enumerate(points):
        a = points[i-1]
        c, d = (points[(i+k) % len(points)] for k in (1, 2))
        for j in range(cuts):
            t = j/cuts
            outline.append(tuple(.5*(2*b[k]+(c[k]-a[k])*t +
                                     (2*a[k]-5*b[k]+4*c[k]-d[k])*t*t +
                                     (-a[k]+3*b[k]-3*c[k]+d[k])*t**3) for k in (0, 1)))
    return outline


def _step(p, delta, scale=1):
    return tuple(v + scale*d for v, d in zip(p, delta))


def _mix(a, b, t):
    return tuple(x+(y-x)*t for x, y in zip(a, b))


def _offsets(outline):
    result = []
    for i, p in enumerate(outline):
        a, b = outline[i-1], outline[(i+1) % len(outline)]
        dx, dz = b[0]-a[0], b[1]-a[1]
        length = hypot(dx, dz)
        result.append((dz/length, -dx/length))
    return result


def _cap(m, mat, footprint, height):
    ring, faces = polygon(footprint)
    for a, b, c in faces:
        m.tri(mat, *((ring[i][0], height, ring[i][1]) for i in (c, b, a)))


def _pavement(m, grout, sand, clay):
    m.box(grout, (0, .009, 0), (18, .018, 14))
    # Large jointed fields stagger by half a bay. A darker perimeter soldier
    # course changes direction at the mitred corners.
    inner_x, inner_z = 8.67, 6.67
    for row in range(8):
        z0, z1 = -inner_z + row*2*inner_z/8, -inner_z + (row+1)*2*inner_z/8
        cuts = [-inner_x + i*(2*inner_x/7) for i in range(1, 7)]
        if row % 2:
            cuts = [-inner_x + (i+.5)*(2*inner_x/7) for i in range(7)]
        for x0, x1 in zip([-inner_x, *cuts], [*cuts, inner_x]):
            m.box(sand, ((x0+x1)/2, .019, (z0+z1)/2), (x1-x0-.013, .010, z1-z0-.013))
    for sign in (-1, 1):
        for count, outer, inner, along_x in ((40, 9, inner_x, True), (32, 7, inner_z, False)):
            for i in range(count):
                t0, t1 = (i+.013)/count, (i+.987)/count
                a, b = outer*(2*t0-1), outer*(2*t1-1)
                c, d = inner*(2*t0-1), inner*(2*t1-1)
                if along_x:
                    tile = ((a, 7*sign), (b, 7*sign), (d, inner_z*sign), (c, inner_z*sign))
                else:
                    tile = ((9*sign, a), (9*sign, b), (inner_x*sign, d), (inner_x*sign, c))
                _cap(m, clay, tile, PAVING)


def _bed(m, outline, soil, grout, coping):
    _cap(m, soil, outline, SOIL)
    offsets = _offsets(outline)
    # Each cast curbstone has a sloped inside shoulder, a chamfered lip and
    # a real grout joint. The earth meets the curb below its lip.
    section = ((-.04, .025), (-.04, .188), (-.023, .204),
               (.113, .204), (.13, .187), (.13, .025))
    rows = [[(x+n[0]*r, y, z+n[1]*r) for r, y in section]
            for (x,z), n in zip(outline, offsets)]
    for i, b in enumerate(rows):
        a = rows[i-1]
        delta = .009/dist(a[2], b[2])
        first = [_mix(p,q,delta) for p,q in zip(a,b)]
        last = [_mix(p,q,1-delta) for p,q in zip(a,b)]
        for j in range(len(section)-1):
            m.quad(coping, first[j], last[j], last[j+1], first[j+1])
            m.quad(grout, a[j], first[j], first[j+1], a[j+1])
            m.quad(grout, last[j], b[j], b[j+1], last[j+1])


def _tube(m, mat, path, radii, sides, phase=0):
    """Smooth tapered rings following a bent limb, with a continuous bark grain."""
    rows = []
    lengths = [0]
    for i, (p, r) in enumerate(zip(path, radii)):
        direction = normalized(subtract(path[min(i+1, len(path)-1)], path[max(i-1, 0)]))
        # Parallel transport the previous cross section through the fork.
        ref = (1,0,0) if not rows else rows[-1][0][1]
        v = normalized(cross(ref, direction)) or (0, 0, 1)
        u = cross(direction, v)
        ring = []
        for j in range(sides):
            a = tau*j/sides + (phase if i == 0 else 0)
            n = tuple(cos(a)*h + sin(a)*k for h,k in zip(u,v))
            ring.append((_step(p, n, r*(1+.045*cos(3*a+phase))), n))
        rows.append(ring)
        if i:
            lengths.append(lengths[-1]+dist(path[i-1],p))
    for i, (a,b) in enumerate(zip(rows,rows[1:])):
        for j in range(sides):
            k = (j+1) % sides
            vertices, normals = zip(a[j], a[k], b[k], b[j])
            # u x v points against the axis, so reverse the loop here.
            m._face(mat, tuple(reversed(vertices)),
                    ((j/sides, -lengths[i+1]), ((j+1)/sides, -lengths[i+1]),
                     ((j+1)/sides, -lengths[i]), (j/sides, -lengths[i])),
                    normals=tuple(reversed(normals)))


def _spray(m, mat, base, angle, reach, rise, width, tilt):
    """Three-dimensional bough card. The photographed twig meets its branch at v=1."""
    dx, dz = cos(angle), sin(angle)
    axis = normalized((dx*reach, rise, dz*reach))
    level = (-dz, 0, dx)
    slope = cross(level, axis)
    across = tuple(cos(tilt)*u+sin(tilt)*v for u,v in zip(level,slope))
    rows = []
    for t, lift in ((0,0), (.49,.11), (1,0)):
        center = (base[0]+t*reach*dx, base[1]+t*rise+lift*width, base[2]+t*reach*dz)
        rows.append([_step(center, across, q*width) for q in (-.5,.5)])
    for j in range(2):
        a,b = rows[j:j+2]
        # The upper-facing normals give an airy, softly lit crown in broad daylight.
        n = normalized((.33*dx,.91,.33*dz))
        m._face(mat, (a[0], a[1], b[1], b[0]),
                ((0,1-j*.5),(1,1-j*.5),(1,.5-j*.5),(0,.5-j*.5)), normals=(n,)*4)


def _tree(m, base, scale, arms, bark, leaf, rng):
    x,z = base
    def at(local):
        return (x+local[0]*scale, SOIL+local[1]*scale, z+local[2]*scale)
    def branch(path, radii, sides):
        _tube(m, bark, [at(p) for p in path], [r*scale for r in radii], sides)
    trunk = ((0,0,0),(.09,.28,-.04),(.16,.88,.015),(.06,1.52,.105),(-.15,2.25,.04))
    branch(trunk, (.38,.27,.222,.21,.17), 10)
    for a in (.3,1.87,3.54,5.21):
        root = (cos(a)*.58,.015,sin(a)*.58)
        branch((root,(cos(a)*.26,.14,sin(a)*.26),trunk[1]),(.027,.11,.165),6)
    for limb, (heading, radius, height, joint) in enumerate(arms):
        a = heading*pi/180
        def tip(angle, r, h):
            return (r*cos(angle),h,r*sin(angle))
        start = trunk[joint]
        elbow = tip(a-.13,.34*radius,2.40+.12*(height-4))
        wrist = tip(a+.06,.57*radius,height-.95)
        branch((start, _mix(start,elbow,.46), elbow,wrist),
               (.15,.145,.106,.064),8)
        # Older, nearly horizontal scaffold limbs grow lower into the open
        # court. Short hanging laterals break up the underside of the crown.
        if scale == 1 and limb in (0,1,2,3):
            low_angle = a + (.57 if limb%2 else -.60)
            reach = radius*1.16
            mid = tip(low_angle-.12,.78*reach,2.88+.20*(limb%2))
            outer = tip(low_angle,reach,3.10+.17*(limb%3))
            branch((elbow, mid,outer),(.093,.066,.025),7)
            for cluster in range(5):
                p = _mix(mid,outer,cluster*.22)
                fan = low_angle+(-1)**cluster*.89
                q = _step(p,(.49*cos(fan),.21,.49*sin(fan)))
                branch((p,q),(.034,.009),5)
                for k in range(8):
                    angle = fan+(k-3.5)*.51
                    _spray(m,leaf,at(_mix(p,q,k/8)),angle,rng.uniform(.70,.98),
                           rng.uniform(-.26,.46),rng.uniform(.61,.92),rng.uniform(-1.3,1.3))
        for fork in (-1,1):
            angle = a+fork*rng.uniform(.18,.37)
            fork_end = tip(angle,.88*radius,height+rng.uniform(-.25,.25))
            knuckle = _mix(wrist, fork_end, .57)
            branch((wrist, _step(knuckle,(0,-.12,0)), fork_end), (.072,.047,.022),6)
            for n in range(3):
                along = .22+n*.34
                origin = _mix(wrist, fork_end, along)
                twig_a = angle + (-1)**n*rng.uniform(.4,1.13)
                twig = _step(origin,(.73*cos(twig_a),rng.uniform(.24,.56),.73*sin(twig_a)))
                branch((origin,twig),(.035,.012),5)
                for k in range(8):
                    fraction = (k+.2)/8
                    p = _mix(origin, twig, fraction)
                    fan = twig_a + (-1)**k*rng.uniform(.40,1.50)
                    length = rng.uniform(.72,1.20)
                    rise = rng.uniform(-.22,.73)
                    _spray(m, leaf, at(p), fan, length*scale, rise*scale,
                           rng.uniform(.63,.99)*scale, rng.uniform(-1.06,1.06))


def _bench(m, stone, metal, timber, lens):
    x,z = BENCH
    for offset in (-1.27,1.27):
        u = x+offset
        m.box(stone, (u,.138,z), (.30,.229,.59))
        m.box(metal, (u,.312,z), (.19,.124,.41))
        m.box(metal, (u,.395,z), (.33,.065,.63))
        m.beam(metal, (u,.34,z-.18), (u,.918,z-.383), .060,.051)
    for i in range(5):
        m.box(timber,(x,.462,z-.241+i*.1205),(3.59,.074,.108))
    m.box(metal,(x,.410,z+.257),(.86,.050,.076))
    m.box(lens,(x,.393,z+.285),(.74,.017,.024))
    for y in (.728,.856):
        depth = -.313-(y-.728)*.32
        m.box(timber,(x,y,z+depth),(3.59,.104,.057))
    for u in (-1.45,.38,1.45):
        m.beam(metal, (x+u,.495,z+.125), (x+u,.694,z+.10), .043)
        m.beam(metal, (x+u,.69,z+.103), (x+u,.69,z-.286), .044,.048)


def _basin(m, stone, glaze, pool):
    x,z = BATH
    # A thrown ceramic watering bowl has an undercut lip, a shallow water
    # meniscus, and a fluted stem. Two low stones let small birds climb out.
    profile = ((.41,SOIL),(.42,.212),(.36,.251),(.25,.275),(.191,.372),(.154,.66),
               (.171,.76),(.25,.793),(.39,.816),(.52,.868),(.607,.945),
               (.627,.978),(.622,1.008),(.597,1.017),(.572,.993),(.54,.953),
               (.41,.888),(.25,.868))
    rings = []
    for i,(r,y) in enumerate(profile):
        rings.append([(x+(r+(.014*cos(12*a) if 4<=i<=6 else 0))*cos(a), y,
                       z+(r+(.014*cos(12*a) if 4<=i<=6 else 0))*sin(a))
                      for a in [tau*k/48 for k in range(48)]])
    for i,(a,b) in enumerate(zip(rings,rings[1:])):
        for j in range(48):
            m.quad(stone if i<3 else glaze,a[j-1],b[j-1],b[j],a[j])
    m.cyl(pool, (x,.955,z), .541,.006,48)


def _stone(m, mat, x,z, radius, height, angle, rng, y=SOIL):
    pebble = radius < .18
    count = 5 if pebble else 8
    rings = []
    skew = rng.uniform(.55,.88)
    radii = [rng.uniform(.84,1.08) for _ in range(count)]
    section = ((-.017,.88,0),(.65,1,.05)) if pebble else (
        (-.017,.82,0),(.35,1,0),(.78,.78,.08),(1,.40,.12))
    for h,scale,shift in section:
        ring = []
        for k,r in enumerate(radii):
            a = tau*k/count
            u,v = (scale*r*cos(a)+shift)*radius, scale*r*skew*sin(a)*radius
            ring.append((x+u*cos(angle)-v*sin(angle),y+h*height+.045*height*sin(a),
                         z+u*sin(angle)+v*cos(angle)))
        rings.append(ring)
    for a,b in zip(rings,rings[1:]):
        for k in range(count):
            m.quad(mat,a[k-1],b[k-1],b[k],a[k])
    if pebble:
        crown = (x+.12*radius,y+height,z)
        for j in range(count):
            m.tri(mat,crown,rings[-1][j],rings[-1][j-1])
    else:
        for j in range(1,count-1):
            m.tri(mat,rings[-1][0],rings[-1][j+1],rings[-1][j])


def _grass(m, mats, x,z,s, phase,rng, flowering):
    # Broad folded blades attach at the crown, then turn over under their own weight.
    for i in range(31):
        a = phase+i*2.400+rng.uniform(-.18,.18)
        dx,dz = cos(a),sin(a)
        spread = rng.uniform(.22,1)
        reach, rise = s*(.25+.49*spread), s*rng.uniform(.49,.86)*(1.12-.33*spread)
        foot = s*spread*.14
        rows = []
        for t,width,h in ((0,.60,0),(.29,1,.76),(.66,.62,1)):
            cx,cy,cz = x+dx*(foot+reach*t),SOIL+rise*h,z+dz*(foot+reach*t)
            w = s*.024*width
            rows.append(((cx-dz*w,cy,cz+dx*w), (cx-.28*w*dx,cy+.25*w,cz-.28*w*dz),
                         (cx+dz*w,cy,cz-dx*w)))
        mat = mats[i%2]
        for first,last in zip(rows,rows[1:]):
            for j in (0,1):
                m.quad(mat, first[j+1],last[j+1],last[j],first[j])
        tip = (x+dx*(foot+reach)+s*.05,SOIL+rise*(.99-.49*spread),z+dz*(foot+reach))
        for j in (0,1):
            m.tri(mat,rows[-1][j+1],tip,rows[-1][j])
    if flowering:
        for i in range(4):
            a = phase+i*1.9
            reach = rng.uniform(.13,.41)*s
            start = (x,SOIL,z)
            end = (x+reach*cos(a),SOIL+s*rng.uniform(.99,1.31),z+reach*sin(a))
            base = _mix(start,end,.69)
            _tube(m,mats[1],(start,base),(.011*s,.010*s),4)
            _tube(m,mats[2],(base,_mix(base,end,.60),end),(.014*s,.043*s,.005*s),5)


def _rosette(m, mats, x,z,s,rng):
    phase = rng.random()*tau
    for i in range(17):
        level = i/17
        a = phase+i*2.40
        radius = s*(.68-.49*level)*rng.uniform(.84,1.1)
        h = s*(.16+.68*level)
        bend = rng.uniform(-.35,.35)
        def section(t, width):
            dx,dz = cos(a+bend*t*t),sin(a+bend*t*t)
            reach = radius*(.52*t+.48*t*t)
            u,v = x+dx*reach, z+dz*reach
            w = width*s*(1-.46*level)
            y = SOIL+t*h+.14*s*(1-level)**2*sin(pi*t)
            # Cupped face and the underside keel lean in the direction of growth.
            return ((u-w*dz,y,v+w*dx),(u+.26*w*dx,y-.21*w,v+.26*w*dz),
                    (u+w*dz,y,v-w*dx),(u+.50*w*dx,y-.42*w,v+.50*w*dz))
        rows = (section(0,.026),section(.28,.11),section(.59,.089),section(.82,.044))
        tip = section(1,0)[0]
        for j in range(4):
            k = (j+1)%4
            mat = mats[1 if j>1 or i%6==0 else 0]
            for lo,hi in zip(rows,rows[1:]):
                m.quad(mat,lo[j],hi[j],hi[k],lo[k])
            m.tri(mat,rows[-1][j],tip,rows[-1][k])


def _sage(m, mats, x,z,s,rng):
    # Arched grey-green flowering stems, each with its own small lavender whorls.
    for i in range(8):
        a = i*2.40+rng.uniform(-.33,.33)
        dx,dz = cos(a),sin(a)
        reach,rise = s*rng.uniform(.18,.53), s*rng.uniform(.50,.90)
        start = (x+.09*s*dx,SOIL,z+.09*s*dz)
        base = (x+dx*reach*.68,SOIL+rise*.50,z+dz*reach*.68)
        top = (x+dx*reach,SOIL+rise,z+dz*reach)
        _tube(m,mats[0],(start,base,top),(.012*s,.009*s,.004*s),4)
        for j in range(4):
            p = _mix(start,base,.26+j*.24)
            angle = a+(-1)**j*1.10
            u,v = cos(angle),sin(angle)
            center = _step(p,(.10*s*u,.05*s,.10*s*v))
            end = _step(p,(.20*s*u,.07*s,.20*s*v))
            sides = [_step(center,(v*.034*s,.01*s,-u*.034*s),q) for q in (-1,1)]
            m.quad(mats[0],p,sides[0],end,sides[1])
        for j in range(2+i%2):
            p = _mix(base,top,.28+j*.29)
            # Small outward-turning tubular flowers in interrupted whorls,
            # with a space between the separate calyces at the stem.
            for k in range(5):
                angle = a+k*tau/5+j*1.14
                u,v = cos(angle),sin(angle)
                end = _step(p,(.043*s*u,(.023+.008*cos(k))*s,.043*s*v))
                left = _step(end,(-.010*s*v,0,.010*s*u))
                right = _step(end,(.010*s*v,0,-.010*s*u))
                lip = _step(end,(.011*s*u,.014*s,.011*s*v))
                m.tri(mats[1],p,left,lip)
                m.tri(mats[1],p,lip,right)


def _groundcover(m, leaf, x,z, radius, heading,rng):
    """Interlocking sprays on a low, sprawling evergreen groundcover."""
    for i in range(30):
        a = i*2.40+heading+rng.uniform(-.21,.21)
        t = rng.uniform(.22,.96)
        p = (x+.69*radius*t*cos(a),SOIL+radius*(.07+.19*(1-t*t)),z+.54*radius*t*sin(a))
        angle = a + rng.uniform(-.81,.81)
        _spray(m,leaf,p,angle,radius*rng.uniform(.38,.74),
               radius*rng.uniform(.03,.31)*(1-t*.58),radius*rng.uniform(.32,.54),
               rng.uniform(-.76,.76))


def _collision_boxes():
    boxes = [((0,PAVING/2,0),(18,PAVING,14),0)]
    for points in (NORTH,SOUTH):
        ring = _curve(points)
        # Horizontal strips fill the soil, staying inside the curved face.
        row_count = 12
        z0,z1 = min(z for x,z in ring),max(z for x,z in ring)
        pitch = (z1-z0)/row_count
        for i in range(row_count):
            limits = []
            for fraction in (.025,.5,.975):
                z = z0+(i+fraction)*pitch
                hits = sorted(x+(z-za)*(u-x)/(zb-za) for (x,za),(u,zb) in
                              zip(ring,ring[1:]+ring[:1]) if min(za,zb)<=z<max(za,zb))
                if hits:
                    limits.append((hits[0],hits[-1]))
            lo,hi = max(v[0] for v in limits),min(v[1] for v in limits)
            boxes.append((((lo+hi)/2,SOIL/2,z0+(i+.5)*pitch),(hi-lo,SOIL,pitch),0))
        # Inset overlapping boxes follow each curb. They also support the
        # narrow crescents of soil between the horizontal strips and curb.
        outer = [_step(p,n,.13) for p,n in zip(ring,_offsets(ring))]
        outer.append(outer[0])
        i = 0
        while i<len(ring):
            end = i+1
            while end<len(ring) and end-i<3:
                a,b = outer[i],outer[end+1]
                dx,dz = b[0]-a[0],b[1]-a[1]
                deviation = max(abs(dx*(p[1]-a[1])-dz*(p[0]-a[0]))/hypot(dx,dz)
                                for p in outer[i+1:end+1])
                if deviation>.025:
                    break
                end += 1
            a,b = outer[i],outer[end]
            dx,dz = b[0]-a[0],b[1]-a[1]
            length = hypot(dx,dz)
            center = ((a[0]+b[0])/2-.32*dz/length,.102,(a[1]+b[1])/2+.32*dx/length)
            boxes.append((center,(length+.046,.204,.64),degrees(atan2(-dz,dx))))
            i = end
    x,z = BENCH
    boxes.extend([((x,.453,z),(3.59,.092,.60),0),((x,.740,z-.345),(3.59,.33,.13),0)])
    for d in (-1.27,1.27):
        boxes.append(((x+d,.222,z),(.30,.396,.59),0))
    for (x,z),r,h in ((OAK,.25,2.12),(MANZANITA,.15,1.06),(BATH,.22,.85)):
        boxes.append(((x,SOIL+h/2,z),(2*r,h,2*r),0))
    for yaw in (0,45):
        boxes.append(((BATH[0],.93,BATH[1]),(1.11,.16,.83),yaw))
    return boxes


COLLIDERS = _collision_boxes()


def build(m):
    rng = Random(7391)
    sand = m.mat("Brisa sand-finished paving","#cfbfa8",.86,finish="concrete")
    grout = m.mat("Brisa recessed warm joints","#918370",.93)
    clay = m.mat("Brisa fired earth soldier course","#b97f61",.79,finish="concrete")
    stone = m.mat("Brisa buff precast coping","#ddcba6",.78,finish="concrete")
    soil = m.mat("Brisa decomposed granite mulch","#a38769",.96,finish="concrete")
    cobble = m.mat("Brisa weathered creek stones","#aca18c",.91,finish="concrete")
    timber = m.mat("Brisa oiled seat timber","#ae794c",.56,finish="wood")
    metal = m.mat("Brisa bronze bench iron","#514e43",.53,.39)
    lens = m.mat("Brisa recessed opal lens","#ffdea9",.40,emission=.68)
    glaze = m.mat("Brisa tidewater glaze","#398d85",.23,.12)
    pool = m.mat("Brisa water on glazed clay","#82b8ac",.16,.19)
    bark = m.mat("Brisa ridged oak bark","#867563",.95,finish="wood")
    leaves = m.cutout("Brisa coast live oak",OAK_SPRAY)
    carpet = m.cutout("Brisa prostrate evergreen",OAK_SPRAY,"#acc2b4")
    sage = m.mat("Brisa silver sage","#91a38d",.85,double_sided=True)
    flower = m.mat("Brisa Cleveland sage whorls","#b59daf",.81,double_sided=True)
    blue = m.mat("Brisa chalk blue rosettes","#80a398",.68)
    teal = m.mat("Brisa shaded succulent keel","#67897c",.76)
    olive = m.mat("Brisa deergrass","#8e994f",.83,double_sided=True)
    straw = m.mat("Brisa sun-cured blades","#abab71",.84,double_sided=True)
    oats = m.mat("Brisa oat seedheads","#c3a475",.84)
    _pavement(m,grout,sand,clay)
    for outline in (NORTH,SOUTH):
        _bed(m,_curve(outline),soil,grout,stone)
    _bench(m,stone,metal,timber,lens)
    _basin(m,stone,glaze,pool)
    for ox,oz,r in ((-.29,.17,.12),(-.37,.11,.084)):
        _stone(m,cobble,BATH[0]+ox,BATH[1]+oz,r,.042,.3,rng,.944)
    _tree(m,OAK,1, ((15,3.01,4.51,3),(72,2.03,4.92,4),(134,2.50,4.26,2),
                     (185,2.52,4.54,3),(238,1.64,4.83,4),(308,2.45,4.37,3),
                     (343,1.34,5.46,4)),bark,leaves,rng)
    _tree(m,MANZANITA,.53, ((32,2.6,4.15,3),(115,2.75,4.3,2),
                              (202,2.25,4.74,2),(279,2.62,4.28,3)),bark,leaves,rng)
    # Different communities follow the two dry washes. Grouped seedheads catch
    # low sun; the large open patches of granite keep sightlines across the court.
    for x,z,s in ((-6.95,-3.3,1),(-7.48,-2.62,.68),(-7.32,-1.90,.75),
                  (-5.95,-5.27,.91),(-.54,-4.84,1.17),(.38,-4.74,.81),(1.24,-5.31,1.13),
                  (5.82,-4.77,.91),(6.67,-5.15,.72),(-6.48,5.16,1.06),(-5.84,5.48,.76),
                  (-1.94,3.80,.85),(-.94,3.67,1.1),(.89,4.91,.73),
                  (4.91,2.03,1.0),(5.71,1.86,.81),(7.22,4.94,.97),(6.83,5.53,.75)):
        _grass(m,(olive,straw,oats),x,z,s,rng.random()*tau,rng,s>.79)
    for x,z,s in ((-7.03,-4.71,.98),(-6.37,-4.42,.51),(-4.37,-2.78,.74),
                  (-3.48,-2.91,.53),(3.34,-4.07,1.06),(4.20,-4.31,.78),(3.69,-4.85,.56),
                  (-4.48,4.42,.91),(-4.86,5.09,.58),(-3.75,4.21,.66),
                  (2.37,2.23,.79),(2.05,2.86,.59),(6.75,2.63,1.04)):
        _rosette(m,(blue,teal),x,z,s,rng)
    for x,z,s in ((-5.38,-2.13,.99),(-6.02,-1.77,.75),(-6.47,-1.39,.67),
                  (-2.38,-4.92,1.15),(-1.71,-5.24,.90),(2.60,-5.16,.82),
                  (5.23,-4.49,.91),(-3.27,5.29,1.06),(-2.61,5.52,.87),
                  (.31,2.91,.89),(.95,2.59,.77),(1.43,2.35,.67),
                  (3.85,4.23,1.05),(3.47,4.81,.86),(7.29,3.82,.77)):
        _sage(m,(sage,flower),x,z,s,rng)
    # Rounded granitic stones thread through the two drifts. Larger stones
    # group in threes; the space between groups carries smaller stream gravel.
    for x,z,r in ((-6.58,-3.89,.57),(-6.05,-4.10,.32),(-6.39,-4.55,.23),
                  (-1.69,-3.45,.58),(-.94,-3.60,.38),(-.45,-3.75,.24),
                  (4.87,-5.16,.53),(4.36,-5.56,.31),(-5.13,4.69,.55),
                  (-5.58,4.56,.34),(-.24,4.34,.66),(.43,4.18,.41),(.83,3.86,.23),
                  (3.80,2.68,.46),(4.25,2.81,.34),(6.79,4.06,.54),(7.28,4.19,.28)):
        _stone(m,cobble,x,z,r,r*rng.uniform(.42,.62),rng.random()*tau,rng)
        for j in range(7):
            a = rng.random()*tau
            gap = r*rng.uniform(.78,1.7)
            rad = rng.uniform(.052,.15)
            _stone(m,cobble,x+gap*cos(a),z+.78*gap*sin(a),rad,.53*rad,a,rng)
    carpet_rng = Random(9662)
    for x,z,r in ((-6.25,-3.18,.89),(-5.60,-3.69,.67),(-5.1,-3.86,.94),(-4.42,-3.38,.61),
                  (-3.38,-3.47,.84),(-3.1,-4.26,.96),(-2.51,-4.46,1.02),(-1.79,-4.42,.65),
                  (.62,-3.70,.79),(1.54,-4.14,.86),(2.28,-4.55,.62),(4.97,-5.55,.85),
                  (5.75,-5.45,.67),(-6.34,4.71,.70),(-5.6,5.25,.78),(-4.96,5.45,.66),
                  (-3.09,4.30,.78),(-2.58,4.57,1.03),(-1.67,4.78,.74),
                  (.20,5.17,.92),(.96,4.63,.65),(1.65,4.25,.84),(1.99,3.57,.70),
                  (4.39,3.72,.92),(5.09,3.59,.77),(5.86,3.16,1.09),(6.41,3.59,.76)):
        _groundcover(m,carpet,x,z,r,carpet_rng.random()*tau,carpet_rng)
