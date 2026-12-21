"""Marea portraits. Local drawing units are millimetres from the eye line.

The face, clothing and hair use the same head joint and palette. A smaller
set of profile stations and control curves preserves the cut at street LOD.
"""
from math import cos, exp, pi, sin, tau

import numpy as np

import make_walker_models as m


JOINT = m.skin(m.HEAD)
EYES_MM = 1578
CHARCOAL, GOLD, WHITE = 21, 23, 25
ROOT, SUN, SHADOW, LOWER_LIP = 26, 27, 28, 29
ROLES = ("bay", "lea", "niko", "crew", "courier", "market")


def _metres(points):
    return (np.asarray(points) + [0, EYES_MM, 0]) * .001


def _surface_uv(mesh, uv):
    """Keep both HEAD IDs, use the unused blend fractions for strand UVs."""
    for i, (u, v) in enumerate(uv, start=len(mesh.rig)-len(uv)):
        mesh.rig[i] = ((m.HEAD+.02+.96*u)/16, (m.HEAD+.02+.96*v)/16)


def _face_hair_uv(mesh, rows):
    width = len(rows[0])
    _surface_uv(mesh, [(i/(width-1), j/(len(rows)-1))
                       for j in range(len(rows)) for i in range(width)])


def _soft_join(mesh, rows, point, factors):
    """Blend the bevels under the eyelids and lips back into the cheeks."""
    start = len(mesh.normal)-len(rows)*len(rows[0])
    for i, (row, factor) in enumerate(zip(rows, factors)):
        for j, (x, y, _) in enumerate(row):
            # Use a 7 mm footprint to avoid shading the diagonal of a face.
            dx = point(x+3.5,y)[2]-point(x-3.5,y)[2]
            dy = point(x,y+3.5)[2]-point(x,y-3.5)[2]
            skin = m.norm(np.array([dx,dy,-7]))
            k = start+i*len(row)+j
            mesh.normal[k] = m.norm((1-factor)*mesh.normal[k]+factor*skin)


def _stroke(mesh, path, widths, slot, facets=6, shade=1, flat=1):
    mesh.stroke(_metres(path), np.array(widths)*.001, slot, JOINT, shade, facets, flat)


def _egg(mesh, center, radii, slot, n, rows=5, shade=1):
    x, y, z = center
    rx, ry, rz = radii
    mesh.patch(_metres([[(x+rx*cos(t)*sin(a), y+ry*sin(t), z-rz*cos(t)*cos(a))
                         for a in np.arange(n)*tau/n]
                        for t in np.linspace(-1.54, 1.54, rows)]), slot, JOINT, shade, wrap=True)


# Horizontal stations through the chin, lips, cheekbone, brow and temples.
# Each is (height, half width, distance to front, distance to back).
_STATIONS = [
    (-110, 11, 87, -57), (-107, 25, 99, -34), (-102, 37, 105, -4),
    (-95, 48, 107, 19), (-87, 57, 106, 34), (-80, 63, 109, 46),
    (-74, 66, 111, 55), (-65, 70, 113, 63), (-57, 72, 114, 70),
    (-50, 74, 114, 75), (-45, 76, 114, 79), (-42, 77, 114, 81),
    (-39, 78, 114, 83), (-35, 80, 114, 86), (-31, 81, 114, 88),
    (-25, 83, 115, 91), (-17, 85, 115, 94), (-10, 86, 114, 96),
    (-4, 86, 113, 97), (3, 85, 113, 98), (10, 85, 114, 98),
    (17, 86, 116, 99), (25, 87, 117, 99), (40, 88, 116, 97),
    (61, 87, 113, 94), (86, 80, 101, 82), (108, 65, 81, 64),
    (123, 43, 55, 42), (130, 8, 17, 7)]

# Width, chin, nasal bridge, tip projection, nose breadth, cheek volume.
_SCULPT = {
    "bay":     ( .99,  3, 16, 16,  .98, 5),
    "lea":     ( .97,  0, 13, 18, 1.00, 7),
    "niko":    ( .94,  2, 18, 17, 1.07, 6),
    "crew":    (1.01,  3, 12, 17, 1.12, 9),
    "courier": ( .95,  1, 10, 16, 1.22, 7),
    "market":  ( .99,  0, 16, 20,  .91, 6)}


def _skull(mesh, role, detail):
    scale, jaw, bridge, tip, breadth, cheek = _SCULPT[role]
    age = {"crew": .6,"niko": .32,"market": 1}.get(role, 0)
    stations = ([0, 3, 7, 13, 19, 23, 26, 28],
                [0, 2, 4, 7, 9, 11, 13, 16, 19, 21, 23, 25, 27, 28],
                [i for i in range(len(_STATIONS)) if i!=27])[detail]
    # Concentrate the angular samples around the nose and lips.
    angles = ([0, 32, 63, 90], [0, 9, 19, 33, 48, 66, 90],
              [0, 3, 6, 9, 12, 15, 19, 23, 28, 34, 41, 49, 59, 70, 80, 90])[detail]
    angles = np.radians([-a for a in angles[:0:-1]] + angles)
    rear = np.linspace(pi/2, 1.5*pi, (5, 9, 9)[detail])[1:-1]
    rings = []
    for i in stations:
        y, width, front, back = _STATIONS[i]
        width = scale*width + jaw*exp(-((y+90)/28)**2)
        # Tuck the hidden upper skull inside the close-cropped fades and the
        # inner liner of the hard hat, even on the sparse street profile.
        upper = m.smooth(37,99,y)
        width *= 1-.22*upper
        front *= 1-.11*upper
        back *= 1-.24*upper
        side = -12 - 61*m.smooth(63, 116, -y)
        row = []
        for a in angles:
            x = width*sin(a)

            def hill(cx, cy, rx, ry):
                return exp(-((abs(x)-cx)/rx)**2-((y-cy)/ry)**2)

            # The ridge narrows at the root and fans out over the alae.
            # Leave a shallow valley between the tip and each nostril.
            nose = (bridge*hill(0,-16, (11-.052*y)*breadth, 29)
                    + tip*hill(0,-35-age*2, 14*breadth, 14 if y>-35 else 9.2)
                    + 12*hill(14*breadth,-37,6.8*breadth,7.4)
                    + 6*hill(0,-42,5,4.3)-2.5*hill(10*breadth,-42,5,3.8)
                    - 1.6*hill(20*breadth,-39,3,7))
            # Brow, infraorbital rim, cheek fat pad, philtrum and chin.
            socket = (-9*hill(36,2,23,14) + 3.5*hill(33,21,30,11)
                      - (1.4+age)*hill(31,-12,21,5) + 1.8*hill(29,-9,18,4))
            cheekbone = (cheek*hill(50,-26-6*age,29,25)
                         + 3*hill(64,-16,20,20) - 1.2*hill(61,-54,19,21))
            jawline = (5*hill(0,-61,34,19)+1.4*hill(5,-52,3.6,7)
                       + 3.6*hill(20,-68,20,25) - 2.4*hill(29,-62,6,6)
                       + 6*hill(0,-94,32,12)-2.4*hill(0,-80,22,6)
                       - (1.3+age*2.5)*hill(23-.48*(y+43),-53,4.2,15))
            relief = nose + socket + cheekbone + jawline
            z = side - (front + side + relief)*max(0, 1-abs(sin(a))**2.18)**.46
            row.append((x, y, z))
        row.extend((width*sin(a), y, side-(back-side)*cos(a)) for a in rear)
        rings.append(row)
    # Turn the underside of the chin in towards the neck. The last ring is
    # inside the neck even when the head turns.
    rings.insert(0, [(x*.55,-106,-36+.2*(z+74)) for x,_,z in rings[0]])
    mesh.patch(_metres(rings), m.SKIN, JOINT, wrap=True)
    # Sample the actual exported triangles. This keeps small freckles and
    # eyebrows seated on the coarser cheeks as well as on the close portrait.
    rows = np.array(rings)[1:, :len(angles)]
    heights = rows[:, 0, 1].tolist()

    def point(x, y, lift=0):
        i = min(len(rows)-2, max(0, np.searchsorted(heights, y)-1))
        v = (y-heights[i])/(heights[i+1]-heights[i])
        a, b = rows[i], rows[i+1]
        j = min(len(angles)-2, max(0, np.searchsorted(a[:, 0]*(1-v)+b[:, 0]*v, x)-1))
        # patch() uses a diagonal from the upper left to the lower right.
        diag = b[j]*v + a[j+1]*(1-v)
        edge = a if x < diag[0] else b
        dx, _, dz = edge[j+1]-edge[j]
        return x, y, diag[2] + (x-diag[0])*dz/dx - lift

    return point


def _stripe(mesh, point, path, slot, lift, shade=1):
    # Variable width ink, drawn from left to right on the local surface.
    path = sorted(path)
    mesh.patch(_metres([[point(x, y+r*w, lift) for x, y, w in path]
                        for r in (-1, 1)]), slot, JOINT, shade)


def _disc(mesh, point, x, y, rx, ry, slot, lift, n=10, shade=1):
    # Two opposed arcs use a single strip, including for the iris gradient.
    mesh.patch(_metres([[point(x-rx*cos(t), y+s*ry*sin(t), lift)
                         for t in np.linspace(.075, pi-.075, n)]
                        for s in (-1, 1)]), slot, JOINT, shade)


def _arch(mesh, point, role, detail, s):
    # A thin feathered medial end, more height over the outside of the iris.
    y0, height, thickness = {
        "lea": (18.7, 5.2, 3.65), "bay": (16.5, 3.7, 3.85),
        "niko": (24.7, 3.4, 3.7), "courier": (16, 5.6, 3.6),
        "crew": (18.8, 4.3, 3.3)}[role]
    def arc(u):
        return y0 + height*sin(pi*u**1.25) - 6*u**6 - 1.2*s*(.35+u)
    steps = np.linspace(.003,.998,17 if detail==2 else 7)
    rows = []
    for r in ((-1,0,1) if detail==2 else (-1,1)):
        line = []
        for u in steps:
            w = thickness*(1-u**1.8)**.72*(1-exp(-38*u))**.45
            line.append(point(s*(13+50*u), arc(u)+w*r, 1.58+.94*(1-r*r)))
        rows.append(line)
    mesh.patch(_metres(rows), m.BROW, JOINT,
               lambda i,p: .73+.25*abs(i//len(steps)-1), reverse=s<0)
    if detail==2:
        _face_hair_uv(mesh,rows)
        for i in range(6):
            x = 12.5+i*1.35
            y = arc(.025*i)
            _stripe(mesh,point,[(s*(x-1.6),y+2.6+.5*sin(i),.08),
                                (s*x,y+.5,.41),(s*(x+3.1),y-2.6,.18)],m.BROW,2.1)


def _eye(mesh, role, detail, point, s):
    # The portrait shader draws a moving iris directly on this curved white.
    # Mid-range pedestrians keep a static iris and one small catchlight.
    if not detail:
        _stripe(mesh,point,[(s*17,-1,.6),(s*35,1,4),(s*53,2,.5)],m.BROW,4)
        return
    female = role in ("lea","crew")
    h = {"lea":6.45,"bay":5.95,"crew":5.40,"niko":5.85,"courier":5.50}[role]
    count = 15 if detail==2 else 7
    steps = np.linspace(-.997,.997,count)

    def edge(t, upper):
        offset = h*(1-.21*t) if upper else -4.45*(1+.16*t)
        return -.2+1.6*t + offset*(1-t*t)**.80

    def eye(x, y, lift):
        t = (x*s-35)/18
        # A spherical front protrudes from the recessed orbital rim.
        return point(x, y, lift+1.25+(5.45-.038*y*y)*max(0,1-t*t))

    def lid(t, upper, offset=0, lift=0):
        return eye(s*(35+18*t),edge(t,upper)+offset,lift)

    spans = (0,.25,.5,.75,1) if detail==2 else (0,.5,1)
    mesh.patch(_metres([[eye(s*(35+18*t),edge(t,False)*(1-u)+edge(t,True)*u,0)
                         for t in steps] for u in spans]),
               m.IVORY,JOINT,lambda i,p: .95-.36*spans[i//count]**3
               -.23*abs(steps[i%count])**3,reverse=s<0)
    if detail==1:
        _disc(mesh,eye,35*s,.85,7,.90*h,m.IRIS,1,7,.21)
        _disc(mesh,eye,35*s+2.3,3,1.65,1.5,m.GLINT,2.1,4)
    for upper in (False,True):
        if detail==2:
            # Rounded, bevelled upper lid and a low roll under the eye.
            rows = []
            for r, lift in ((0,.45),(.19,1.8),(.55,1.45),(1,-.38)):
                line = []
                for t in steps:
                    x = s*(35+18*t+2.8*r*t)
                    y = edge(t,upper)+(1-.63*t*t)*r*(7.3 if upper else -7.5)
                    inner = eye(s*(35+18*t),edge(t,upper),0)
                    outer = point(x,y)
                    z = outer[2]+(inner[2]-outer[2])*(1-r)-lift*(1-.58*t*t)
                    line.append((x,y,z))
                rows.append(line)
            mesh.patch(_metres(rows),SHADOW,JOINT,
                       lambda i,p: (.65,.86,.98,1)[i//count],reverse=(s<0)==upper)
            _soft_join(mesh, rows, point, (.28,.33,.62,.97) if upper else (.29,.51,.79,.98))
            if upper:
                _stripe(mesh,point,[(s*(35+19*t),edge(t,True)+6.8*(1-.57*t*t),
                                     .075+.42*(1-t*t)) for t in steps[1:-1]],m.SKIN,1,.51)
        lines = []
        for f in (-.22,.78):
            line = []
            for t in steps:
                width = ((1.85 if female else 1.42) if upper else .51)
                width *= (.075+.77*(1-t*t)+.64*max(0,t))
                line.append(lid(t,upper,width*f,1.94 if upper else 1.01))
            if upper:
                line.append(point(s*(57 if female else 55),3.7+f*.23,2))
            lines.append(line)
        mesh.patch(_metres(lines),m.LASH,JOINT,reverse=s<0)
    if female and detail==2:
        for t in (.44,.59,.73,.85):
            mesh.patch(_metres([[lid(t,True,.65,2),lid(t+.08,True,.58,2)],
                                [lid(t+.098,True,4.3,2.25),lid(t+.113,True,4.22,2.25)]]),
                       m.LASH,JOINT,reverse=s<0)
    _arch(mesh,point,role,detail,s)


def _lips(mesh, role, detail, point):
    # Both lips and the inner seam share vertices along their borders.
    # The expression shader can separate these edges without cracks.
    fullness = {"lea":1.1,"bay":.86,"niko":.93,"crew":.85,"courier":1.17,"market":.77}[role]
    steps = np.linspace(-.995,.995,21 if detail==2 else 9)
    seam = []
    for sign in (-1,1):
        rows = []
        for f in ((0,.26,.61,.90,1) if detail==2 else (0,.55,1)):
            row = []
            for t in steps:
                w = 1-t*t
                height = (8.25*w**1.3 if sign<0 else
                          (4.9+1.65*exp(-((abs(t)-.27)/.17)**2))*w**1.08)
                y = -64+2*t*t-.9*t+sign*(.09+.5*w+height*f*fullness)
                lift = .85+w*(2.45*(1-f)+2.25*sin(f*pi))
                row.append(point((31 if role=="lea" else 29)*t,y,lift))
            rows.append(row)
        mesh.patch(_metres(rows),m.LIP if sign>0 else LOWER_LIP,JOINT,
                   lambda i,p: .72+.26*sin(pi*(.17+.77*(i//len(steps))/(len(rows)-1))),
                   reverse=sign<0)
        if detail==2:
            _soft_join(mesh,rows,point,(0,.02,.1,.38,.84))
        seam.append(rows[0])
    mesh.patch(_metres(seam),CHARCOAL,JOINT,.74)


def _whiskers(mesh, role, detail, point, s):
    top = role=="niko"
    steps = np.linspace(.002,.998,17 if detail==2 else 6)
    rows = []
    for r in ((-1,0,1) if detail==2 else (-1,1)):
        line = []
        for t in steps:
            x = .8+(29 if top else 26)*t
            w = (3.6 if top else 2.2)*sin(pi*t)**.46*(1.2-.52*t)
            y = -52-6.2*t**1.58+.4*sin(4*pi*t)+w*r
            line.append(point(s*x,y,1.25+.83*(1-r*r)))
        rows.append(line)
    mesh.patch(_metres(rows),m.BROW,JOINT,lambda i,p:.70+.28*abs(i//len(steps)-1),
               reverse=s<0)
    if detail==2:
        _face_hair_uv(mesh,rows)
        for j in range(7):
            x = 3.3+j*3.1
            y = -50-.16*x+.63*sin(2.42*j)
            _stripe(mesh,point,[(s*x,y+1.3,.09),(s*(x+1.7),y,.35),
                                (s*(x+5),y-2,.08)],m.BROW,2.45)


def _smile(mesh, role, detail, point):
    _lips(mesh,role,detail,point)
    for s in (-1,1):
        nose = _SCULPT[role][4]
        _stripe(mesh,point,[(s*x*nose,y,w) for x,y,w in
                            [(6,-43,.15),(8,-42,.86),(11,-41,1.19),
                             (14,-40.7,.98),(16,-41.3,.09)]],m.FRECKLE,1.38,.55)
        if detail==2:
            _stripe(mesh,point,[(s*x*nose,y,w) for x,y,w in
                                [(16,-42.2,.09),(18,-41,.48),(20,-38,.44),(21,-35,.12)]],
                    m.SKIN,1.1,.60)
            if role in ("crew","market","niko"):
                _stripe(mesh,point,[(s*x,y,w) for x,y,w in
                                    [(23,-43,.11),(28,-50,.49),(33,-60,.67),(35,-69,.1)]],
                        m.SKIN,.94,.58)
            if role in ("lea","bay","crew"):
                for j in range(7 if role=="lea" else 3):
                    x = 14+(j*17+3*s)%48
                    y = -21+9*cos(3.55*j+s)-.125*x
                    r = .46+.59*sin(j*4.82-.21*s)**2
                    _disc(mesh,point,s*x,y,r,.84*r,m.FRECKLE,.64,4)
        if role in ("niko","courier"):
            _whiskers(mesh,role,detail,point,s)
    if role in ("niko","courier"):
        cols = np.linspace(-1,1,15 if detail==2 else 6)
        length = 6 if role=="courier" else 2
        rows = [[(x*18,-106,-60+7*x*x) for x in cols],
                [(x*21,-110-length+6*x*x,-89+14*x*x) for x in cols]]
        for y,r,h in [(-106,23,4),(-101,26,4),(-95,25,3),(-90,21,2.4),(-86,17,1.1)]:
            rows.append([point(x*r,y+(.86*cos(11*x)-6*x*x)*(y+106)/20,h) for x in cols])
        mesh.patch(_metres(rows),ROOT,JOINT,
                   lambda i,p: .49+.48*cos(240*p[0]+53*p[1])**2)
        if detail==2:
            _face_hair_uv(mesh,rows)


def _ears(mesh, role, detail, s):
    n = 10 if detail == 2 else 6
    # Tuck the lobe into the jaw. The helix opens behind the top of the ear.
    stations = [(-46,74,-13,4,5),(-42,77,-14,8,9),(-32,81,-11,10,12),
                (-17,83,-8,11,15),(-4,84,-6,10,14),(3,82,-5,7,9),(5,81,-5,2,2)]
    if detail==1:
        stations = stations[::2]
    mesh.patch(_metres([[(s*x+rx*sin(a),y,z-rz*cos(a)) for a in np.arange(n)*tau/n]
                        for y,x,z,rx,rz in stations]),m.SKIN,JOINT,.91,wrap=True)
    if detail == 2:
        _egg(mesh,(s*89,-19,-16),(4.5,15,7),m.SKIN,7,5,.62)
        _stroke(mesh,[(s*x,y,z) for x,y,z in [(84,-33,-20),(90,-19,-19),
                (91,-7,-17),(87,1,-12),(91,-3,-1),(94,-16,-4),(90,-25,-10)]],
                [1,2.4,3,3.3,3,2.8,.4],m.SKIN,5)
    if role in ("lea", "crew", "market", "courier", "bay"):
        if role == "bay" and s < 0:
            return
        r = 9 if role in ("lea", "crew", "market") else 6
        path = [(s*(84+4*cos(a)), -39-r+r*sin(a), -17+r*cos(a))
                for a in np.linspace(0, tau, 13 if detail==2 else 7)]
        _stroke(mesh, path, [2.4]*len(path), GOLD, 5 if detail==2 else 3)
    else:
        _egg(mesh,(s*84,-38,-20),(3.3,3.3,3.3),GOLD,6,4)


def _frames(mesh, role, detail):
    sun = role == "market"
    color = CHARCOAL if sun else GOLD
    for s in (-1, 1):
        outline = [(10,12), (13,18), (24,20), (52,21), (71,20), (77,17), (76,9),
                   (70,-11), (63,-18), (51,-20), (29,-20), (19,-17), (15,-10)]

        def lens(x, y):
            return (s*x, y, -137 + .0036*x*x-.11*y)

        if sun:
            mesh.patch(_metres([[lens(x,y) for x,y in edge] for edge in
                                [[(14,-6),(20,-17),(30,-20),(52,-20),(64,-18),(70,-11),(76,9)],
                                 [(10,12),(13,18),(24,20),(52,21),(71,20),(77,17),(77,14)]]]),
                       CHARCOAL, JOINT, lambda i,p: .55 if i<7 else 1, reverse=s < 0)
        if not detail:
            if not sun:
                outline = [(10,14),(75,15),(64,-17),(20,-17),(10,14)]
                mesh.patch(_metres([[lens(40+(x-40)*f,y*f) for x,y in outline]
                                    for f in (1,.74)]), color, JOINT, reverse=s > 0)
            mesh.patch(_metres([[lens(74,13+f), (s*86,9+f,-79), (s*88,1+f,-9)]
                                for f in (-2.3,2.3)]),color,JOINT,reverse=s<0)
            continue
        path = [lens(x,y) for x,y in outline+outline[:1]]
        r = 4.7 if sun else 3.4
        _stroke(mesh, path, [r if y>4 else r*.67 for _,y,_ in path], color,
                6 if detail==2 else 3, .77)
        _stroke(mesh, [lens(75,14), (s*85,12,-92), (s*87,3,-21), (s*87,-8,2)],
                [4,4,3,2], color, 5)
        if detail == 2:
            _egg(mesh, lens(72,16), (4,2.3,4), GOLD, 6, 4)
            _stroke(mesh, [lens(21,22), lens(32,23), lens(44,23)], [.1,.9,.13], WHITE, 4)
    if detail:
        _stroke(mesh,[(-12,10,-137),(0,14,-140),(12,10,-137)],[3.4,3.7,3.4],color,5)
    else:
        mesh.patch(_metres([[(-12,10+r,-137),(0,14+r,-140),(12,10+r,-137)]
                            for r in (-3,3)]),color,JOINT)


def head(mesh, role, detail):
    start = len(mesh.pos)
    point = _skull(mesh, role, detail)
    neck = .93 if role in ("lea", "market") else 1.04
    mesh.profile([(1.365,0,.001,.083,.061), (1.412,0,0,.060*neck,.053),
                  (1.459,0,-.013,.048*neck,.046), (1.517,0,-.013,.054*neck,.056)],
                 m.SKIN, lambda p: m.skin(m.CHEST,m.HEAD,m.smooth(1.405,1.503,p[1])),
                 (8,12,18)[detail], shade=lambda i,p: 1-.27*m.smooth(1.423,1.478,p[1]))
    if detail==2:
        # A soft tangent transition where the neck enters the skull. Leave
        # the jaw line in front and the sewn chest ring at 1.412 m intact.
        for i in range(start,len(mesh.pos)):
            x,y,z = mesh.pos[i]
            if 1.45<y<1.518:
                radial = np.array([x/neck,-.012,z+.013])
                distance = np.hypot(radial[0],radial[2])
                w = 1-m.smooth(.002,.019,abs(distance-.051))
                w *= m.smooth(-.087,-.049,z)
                mesh.normal[i] = m.norm((1-.79*w)*mesh.normal[i]+.79*w*m.norm(radial))
    for s in (-1, 1):
        if role != "market":
            _eye(mesh, role, detail, point, s)
        if detail:
            _ears(mesh, role, detail, s)
        else:
            _stripe(mesh, point, [(s*15,20,1), (s*42,24,4), (s*57,19,.7)], m.BROW, 2)
    if detail:
        _smile(mesh, role, detail, point)
    else:
        _stripe(mesh, point, [(-26,-58,.7), (0,-65,2.4), (26,-62,.7)], m.FRECKLE, 3)
    if role in ("market", "niko"):
        _frames(mesh, role, detail)


def _lock(mesh, path, detail, shade=1, slot=m.HAIR, flat=.62, accent=False, smooth=False):
    """Oval, tapered cross sections with a narrow ridge catching the sun."""
    guide = np.array(path, dtype=float)
    if detail < 2:
        guide = guide[np.round(np.linspace(0,len(path)-1, len(path)//2+2)).astype(int)]
    elif smooth:
        # Split long waves at cubic midpoints. Tangents agree at every join.
        extended = np.vstack([guide[0],guide,guide[-1]])
        midpoints = (9*(guide[:-1]+guide[1:])-extended[:-3]-extended[3:])/16
        guide = np.vstack([np.stack([guide[:-1],midpoints], axis=1).reshape(-1,4),guide[-1]])
    if detail==2:
        guide[1:-1] = (.19*guide[:-2]+.62*guide[1:-1]+.19*guide[2:])
    n = 6 if detail == 2 else 4
    rows = []
    for i, (x, y, z, width) in enumerate(guide):
        p = np.array([x,y,z])
        axis = m.norm(guide[min(i+1,len(guide)-1),:3]-guide[max(0,i-1),:3])
        if i == 0:
            normal = m.norm(p - [0,20,-7])
        normal = m.norm(normal - np.dot(axis,normal)*axis)
        along = np.cross(axis,normal)
        rows.append([p+width*(along*sin(a)+normal*cos(a)*flat)
                     for a in np.arange(n)*tau/n])
    def sheen(i,p):
        u = (i//n)/(len(rows)-1)
        edge = cos(tau*(i%n)/n)
        return shade*(.65+.26*edge+.09*sin(pi*u)+(.12 if accent else 0)*edge*edge)

    start = len(mesh.pos)
    mesh.patch(_metres(rows),slot,JOINT,sheen,wrap=True,reverse=True)
    if detail==2:
        # A mirrored wrapping coordinate leaves no seam on the back of a curl.
        if slot==m.HAIR:
            _surface_uv(mesh, [(abs(1-2*(c+1)/n), r/(len(rows)-1))
                               for r in range(len(rows)) for c in range(n)])
        # Blend each lock's own normal with its neighbours along the flow,
        # retaining a soft change of value even where the width drops quickly.
        normals = np.array(mesh.normal[start:]).reshape(-1,n,3)
        normals[1:-1] = .21*normals[:-2]+.58*normals[1:-1]+.21*normals[2:]
        normals /= np.maximum(1e-10,np.linalg.norm(normals,axis=2,keepdims=True))
        mesh.normal[start:] = normals.reshape(-1,3)


def _cap(mesh, role, detail):
    short = role in ("niko", "courier")
    bob = role == "market"
    width = 103 if bob else (93 if short else 98)
    height = {"niko": 129, "courier": 141}.get(role,145)
    back = -76 if bob else (-70 if role == "bay" else -55)
    depth = 119 if short else 127

    def scalp(a, t, extra=0):
        # Recede at the temples to leave the ears and the frame arms clear.
        front = m.smooth(-.52, .94, cos(a))
        hairline = {"courier": 69, "niko": 75, "lea": 75, "market": 61}.get(role,72)
        end = back+(hairline-back)*front + 3*cos(6*a+.75)-2.4*cos(11*a+.18)
        end += 1.22*sin(19*a+.46)
        if role == "courier":
            end += 26*abs(sin(a))**4
        if bob:
            end -= 24*abs(sin(a))**4
        end += 11*abs(sin(a))**12
        angle = .001+t*(np.arccos((end-12)/(height-12))-.001)
        y = 12+(height-12)*cos(angle)
        if role=="courier":
            y += 11*max(0,sin(2*angle))**2*(1-m.smooth(.55,.95,t))
        mass = sin(angle)
        if bob:
            mass = max(mass, .96*m.smooth(.46,.79,t))
        if short:
            # A padded crown under the coils sits on a close taper. Leave a
            # smaller strip of exposed fade at the forehead than at the ear.
            threshold = .71 if role == "courier" else .85
            pad = 1-m.smooth(threshold,threshold+.14,t)
            mass *= 1+.08*pad+.21*(1-t)**3
            mass *= 1-.07*m.smooth(.86,1,t)*front
            y += 6*pad
        mass *= 1+.013*cos(a*(11 if short else 8)+3*t)
        if role == "crew":
            mass *= 1-.23*m.smooth(18,73,y)
            y -= .41*max(0,y-48)
        # A ten-sided cap cuts further inside a temple than the smooth profile.
        # Compensate in the lateral direction without extending the fringe.
        lateral = 1
        if not detail:
            lateral += abs(sin(a))*(.178*(1-m.smooth(20,41,y)) if role=="crew" else .115)
        inset = 1-.07*m.smooth(.85,1,t)*front if not detail and not short else 1
        return np.array([(width*mass*lateral+extra)*sin(a), y,
                         -10-(depth*mass*inset+extra)*cos(a)])

    n, rows = [(10,4),(20,6),(32,8)][detail]
    points = [[scalp(a,t) for a in np.arange(n)*tau/n] for t in np.linspace(1,0,rows)]
    points.insert(0,[p*.82+[0,7,-4] for p in points[0]])
    mesh.patch(_metres(points), ROOT if detail else m.HAIR, JOINT, wrap=True)
    return scalp


def _coils(mesh, role, detail, scalp):
    # Short fade, full at the crown. Each individual curl turns back into
    # the cap, giving an irregular hairline without transparent hair cards.
    courier = role == "courier"
    if not detail:
        _egg(mesh, (0,99,-12), (88,59,103), m.HAIR, 8, 4)
        return
    counts = (4,9,14,19) if detail==2 else (4,9,13)
    for k,count in enumerate(counts):
        for i in range(count):
            a = tau*(i+.48*k+.11*sin(i*2.4))/count
            t = (k+.74+.26*cos(i*4.8+k))/(len(counts)-.26)
            sway = .72+.22*m.smooth(-.3,1,cos(a))
            factor = .73+.24*m.smooth(.12,.95,cos(a)) if courier else 1
            p = scalp(a,t*sway*factor)
            normal = m.norm(p-[0,14,-10])
            along = np.array([cos(a),0,sin(a)])
            up = np.cross(along,normal)
            size = (11.4 if courier else 14.2)*(1+.14*cos(9*a))
            size *= 1-.27*abs(sin(a))**4*t*t
            if detail == 1:
                _egg(mesh, p, (size*1.35, size*1.3, size*1.35), m.HAIR, 5, 4)
            else:
                path = []
                for j,u in enumerate(np.linspace(0,1,6)):
                    lift = (-1.12,.25,.79,.73,.32,-.86)[j]
                    q = p+size*(.79*cos(5.2*u)*along+.73*sin(5.2*u)*up+lift*normal)
                    path.append(q)
                _lock(mesh,[(*q,r*size) for q,r in zip(path,[.72,1.04,1.03,.86,.61,.27])],
                      detail,.87+.12*sin(7*a),flat=.77)


def _bun(mesh, detail):
    _egg(mesh, (17,159,68), (74,64,69), ROOT, (8,12,14)[detail], (4,5,6)[detail])
    if not detail:
        return
    n = 8 if detail==2 else 5
    for i in range(n):
        a = i*tau/n
        path=[]
        for u in np.linspace(0,1,8):
            phi = a+(2.65+.78*cos(3*a))*u
            r = (73+8*cos(3*a))*sin(pi*u)**.54
            path.append((17+r*cos(phi),100+118*u+12*sin(a)+7*cos(2*phi),63+r*sin(phi),
                         4+21*sin(pi*u)**.4))
        _lock(mesh, path, detail, .96 if i%2 else .81, accent=i%2==0,smooth=i%4==0)
    _stroke(mesh, [(43,146,-57), (56,140,-65), (76,127,-64), (89,113,-49)],
            [4,5,5,4], GOLD, 7 if detail==2 else 4)


def _helmet(mesh, detail):
    # A raised centre rib and swept visor distinguish the harbour hard hat.
    profile = [(29,95,115,-10), (28,116,146,-17), (33,117,148,-17),
               (36,110,131,-9), (50,109,130,-9), (85,101,119,-9),
               (115,86,99,-8), (140,62,70,-7), (151,36,43,-7), (155,2,2,-7)]
    def shell(p,a,i):
        x,y,z = p
        return x, y+.014*cos(a)*m.clamp(((EYES_MM+150)*.001-y)/.085), z
    mesh.profile([((EYES_MM+y)*.001,0,z*.001,rx*.001,rz*.001) for y,rx,rz,z in profile],
                 m.HAT, JOINT, (8,16,24)[detail], shell)
    _egg(mesh, (0,-68,112), (54,49,56), ROOT, (7,9,13)[detail])
    if not detail:
        return
    for x in (-28,0,28):
        dy = .32*abs(x)
        _stroke(mesh, [(x,80,-119), (x,124-dy*.61,-96), (x,146-dy*.61,-65),
                       (x,154-dy*.61,-8), (x,137-dy*.61,55), (x,92,98)],
                [2,5,7,8,7,1], m.HAT, 6, .94)
    mesh.patch(_metres([[(-17,68,-139),(0,68,-140),(17,68,-139)],
                        [(-15,90,-132),(0,90,-133),(15,90,-132)]]),
               CHARCOAL, JOINT)
    for s in (-1,1):
        _lock(mesh, [(39*s,57,-75,14), (65*s,40,-87,13), (78*s,25,-81,12),
                     (82*s,9,-66,10), (75*s,-17,-65,8), (85*s,-40,-77,5),
                     (84*s,-59,-73,2), (77*s,-65,-63,.3)], detail, slot=SUN, smooth=True)
    if detail == 2:
        for i in range(7):
            a = tau*i/7
            _lock(mesh, [(0,-36,77,18), (30*sin(a),-41,130,21),
                         (49*sin(a),-61+20*cos(a),133+31*cos(a),20),
                         (43*sin(a),-96+7*cos(a),134+39*cos(a),16),
                         (51*sin(a),-119,126+42*cos(a),7),
                         (66*sin(a),-117,108+40*cos(a),.3)], detail)


def _bay_nape(mesh, detail, scalp):
    # Seen continuously by the chase camera. The lower layer curls back up
    # towards the ears. A second layer crosses it from the crown to the nape.
    n = 10 if detail==2 else 7
    for i in range(n):
        a = .89+i*(tau-1.78)/(n-1)
        path=[]
        side = 1 if a<pi else -1
        for u in np.linspace(0,1,10):
            wave = sin(6*u+.8*cos(a*3))
            b = a + side*(.20*wave-.15*(1-u))
            p = scalp(b,.23+.82*u, 2+6*wave)
            p[1] += 8*cos(2.6*i)-10*u**3+24*u**10
            p += np.array([sin(a),0,-cos(a)])*(9*sin(pi*u)+7*u**6)
            width = 2+26*sin(pi*u)**.58
            path.append((*p,width))
        _lock(mesh,path,detail,.92+.08*cos(4*i),accent=i%3==0)
    if detail != 2:
        return
    for side in (-1,1):
        def sweep(path,accent=False):
            _lock(mesh,[(side*x,y+5*side,z+14*sin(i*pi/(len(path)-1)),r)
                        for i,(x,y,z,r) in enumerate(path)],
                  detail,smooth=True,accent=accent)
        sweep([(-12,135,13,9), (24,137,43,23), (46,114,80,27),
               (47,85,103,23), (59,66,103,19), (83,64,78,13),
               (99,79,63,5), (97,88,49,.7)], True)
        sweep([(-8,66,99,10), (26,64,110,24), (43,41,117,25),
               (55,17,109,23), (78,14,87,18), (100,33,69,8),
               (114,43,35,.6)])
    _lock(mesh, [(23,123,48,8),(-9,117,82,17),(-21,92,111,25),
                 (-11,72,131,22),(10,67,133,18),(22,74,128,12),
                 (26,89,116,7),(15,99,108,.8)],detail,smooth=True,accent=True)


def _waves(mesh, role, detail, scalp):
    bay = role == "bay"
    lea = role == "lea"
    if lea:
        _bun(mesh, detail)
    if not detail:
        return
    if bay:
        _bay_nape(mesh, detail, scalp)
    else:
        _sides(mesh, detail, scalp, lea)
    _fringe(mesh, detail, bay, lea)


def _sides(mesh, detail, scalp, lea):
    n = (9 if lea else 16) if detail == 2 else 9
    for i in range(n):
        a = .72+i*(tau-1.44)/(n-1)
        path = []
        sign = 1 if a<pi else -1
        for u in np.linspace(0,1,8):
            phase = sin(a*5+u*tau)
            b = a + sign*(-.52*(1-u)+.11*phase)
            t = .19 + u*.80
            p = scalp(b,t,4+5*phase)
            if not lea:
                p[1] += 12*phase-13*u**3+31*u**7
                p += np.array([sin(a),.25,-cos(a)])*22*u**7
                p += np.array([sin(a),.2,-cos(a)])*19*sin(pi*u)**3
            width = 28*(.065+.96*sin(pi*u)**.68)
            path.append((*p,width))
        _lock(mesh,path,detail,.92+.08*cos(4*i),accent=i%4==0)


def _fringe(mesh, detail, bay, lea):
    # Independent left and right fringe, including the curl falling across
    # the forehead and the thin, escaping tendrils beside Lea's gold hoops.
    for s in (-1,1):
        rise = 0 if s==1 else -7
        def fore(curve, slot=m.HAIR, accent=False, smooth=False):
            _lock(mesh, [(s*x,y+rise,z,r) for x,y,z,r in curve],
                  detail,slot=slot,accent=accent,smooth=smooth)
        fore([(-5,99,-61,13), (21,120,-91,24), (46,115,-107,26),
              (60,83,-110,25), (73,63,-101,20), (98,61,-78,16),
              (105,79,-52,8), (90,98,-31,.4)], accent=True,smooth=True)
        fore([(2,76,-90,8), (18,97,-113,16), (38,87,-118,20),
              (45,62,-117,17), (64,48,-111,16), (82,32,-93,15),
              (85,19,-68,14), (80,11,-45,10), (72,7,-24,5)],accent=True,smooth=True)
        if lea:
            fore([(44,69,-109,10), (61,46,-111,14), (76,28,-104,12),
                  (81,6,-89,11), (72,-20,-81,8), (72,-36,-89,6),
                  (83,-57,-102,4.7), (84,-73,-103,3.8), (75,-88,-94,2.4),
                  (72,-106,-88,1.4), (83,-124+s*8,-83,.24)],smooth=True)
            if detail==2:
                fore([(27,105,-102,3.5),(35,114,-119,3),(53,103,-121,4.5),
                      (61,74,-114,2.5),(77,55,-108,2.2),(85,52,-88,.2)],smooth=True)
                fore([(46,139,14,4),(68,173,27,6),(79,170,43,4),
                      (81,158,58,3),(75,133,54,1),(65,119,42,.35)],smooth=True)
        elif not bay:
            fore([(44,62,-104,12),(69,49,-106,20),(90,33,-99,19),
                  (101,9,-80,15),(87,-13,-69,11),(95,-38,-61,7),
                  (113,-46,-46,3),(124,-29,-29,.32)],smooth=True)
        if detail == 2 and not lea:
            fore([(37,124,-40,6), (68,112,-65,16), (83,90,-69,17),
                  (96,83,-57,16), (111,91,-44,7), (105,108,-32,.5)])
    if bay:
        _lock(mesh, [(-42,104,-53,7),(-30,132,-84,22),(4,127,-116,28),
                     (20,94,-132,24),(12,64,-142,21),(0,47,-136,14),
                     (8,33,-130,9),(22,31,-126,4),(28,40,-121,.35)],
              detail,accent=True,smooth=True)
    if detail == 2:
        for s in (-1,1):
            _lock(mesh, [(s*31,101,-72,5), (s*41,117,-107,6), (s*68,110,-102,4),
                         (s*82,91,-108,2.4), (s*88,66,-102,.24)], detail)


def hair(role, detail):
    mesh = m.Mesh(("Far","Mid","")[detail]+"Hair"+role.title())
    scalp = _cap(mesh, role, detail)
    if role in ("niko", "courier"):
        _coils(mesh, role, detail, scalp)
    elif role == "crew":
        _helmet(mesh, detail)
    else:
        _waves(mesh, role, detail, scalp)
    return mesh
