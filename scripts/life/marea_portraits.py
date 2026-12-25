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
ROOT, STRANDS, SHADOW, LOWER_LIP = 26, 27, 28, 29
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
    (-110, 7, 85, -57), (-107, 21, 97, -34), (-102, 32, 103, -4),
    (-95, 42, 106, 19), (-87, 51, 107, 34), (-80, 57, 109, 46),
    (-74, 61, 111, 55), (-65, 66, 113, 63), (-57, 70, 114, 70),
    (-50, 74, 114, 75), (-45, 76, 114, 79), (-42, 77, 114, 81),
    (-39, 78, 114, 83), (-35, 80, 114, 86), (-31, 81, 114, 88),
    (-25, 83, 115, 91), (-17, 85, 115, 94), (-10, 86, 114, 96),
    (-4, 86, 113, 97), (3, 85, 113, 98), (10, 85, 114, 98),
    (17, 86, 116, 99), (25, 87, 117, 99), (40, 88, 116, 97),
    (61, 87, 113, 94), (86, 80, 101, 82), (108, 65, 81, 64),
    (123, 43, 55, 42), (130, 8, 17, 7)]

# Width, chin, nasal bridge, tip projection, nose breadth, cheek volume.
_SCULPT = {
    "bay":     (1.00,  3, 16, 15,  .95, 6),
    "lea":     ( .98,  0, 11, 18, 1.02, 8),
    "niko":    ( .96,  4, 18, 17, 1.08, 7),
    "crew":    (1.03,  3, 11, 16, 1.13, 9),
    "courier": ( .96,  1,  9, 15, 1.26, 7),
    "market":  ( .97, -1, 17, 21,  .94, 5)}

# Individual bone landmarks. The distances are adjustments in millimetres
# to chin length, chin breadth, jaw angle, zygoma, chin projection, nasal tip.
_LANDMARKS = {
    "bay":     ( 2.4, 2.5,  2.1, 1.0, 2.8,  .1),
    "lea":     (  .4,  .4, -1.1, 1.7,  .6, 1.1),
    "niko":    ( 4.0, 2.2,  1.8, 3.2, 5.0,-2.3),
    "crew":    (-3.0, 1.0,   .3,  .2, -.8, 1.8),
    "courier": ( 1.4,  .4, -1.5, 4.1, 2.4, 1.0),
    "market":  (-1.0, -.5, -2.0,  .3,-1.7,-3.3)}


def _jaw_height(role,y):
    return y-_LANDMARKS[role][0]*m.smooth(72,110,-y)


def _skull(mesh, role, detail):
    scale, jaw, bridge, tip, breadth, cheek = _SCULPT[role]
    length, chin, angle, zygoma, projection, tip_y = _LANDMARKS[role]
    hard = role in ("bay","niko","courier")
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
        width += (chin*exp(-((y+105)/13)**2)+angle*exp(-((y+75)/19)**2)
                  + zygoma*exp(-((y+21)/17)**2)+2.5*age*exp(-((y+69)/13)**2))
        y = _jaw_height(role,y)
        # Tuck the hidden upper skull inside the close-cropped fades and the
        # inner liner of the hard hat, even on the sparse street profile.
        upper = m.smooth(37,99,y)
        width *= 1-.22*upper
        front *= 1-.11*upper
        back *= 1-.24*upper
        side = -12 - 61*m.smooth(58+angle,117+length,-y)
        # A broader mandibular plane on BAY and Nico, softer malar pads on
        # Lea. A small lateral shift keeps the bridge and chin off perfect symmetry.
        center = .94*exp(-((y+96)/18)**2)*(-1 if role in ("bay","lea") else 1)
        # Turn gradually from the broad malar pad towards the chin.
        side_power = 2.13+(.06 if hard else -.19)*m.smooth(42,91,-y)
        row = []
        for a in angles:
            x = center+width*sin(a)

            def hill(cx, cy, rx, ry):
                return exp(-((abs(x)-cx)/rx)**2-((y-cy)/ry)**2)

            # The ridge narrows at the root and fans out over the alae.
            # Leave a shallow valley between the tip and each nostril.
            nose = (.93*bridge*hill(0,-16, (12.7-.048*y)*breadth, 29)
                    + tip*hill(0,-35+tip_y, 14.8*breadth, 14 if y>-35 else 9.2)
                    + (10+2*breadth)*hill(14*breadth,-37+tip_y*.55,6.7*breadth,7.1)
                    + 5.5*hill(0,-42+tip_y*.6,5.6,4.9)-3*hill(10*breadth,-42,4,3.8)
                    - 2*hill(20*breadth,-39,3.7,7))
            # Brow, infraorbital rim, cheek fat pad, philtrum and chin.
            socket = (-(10 if hard else 8.3)*hill(36,2,23,14)
                      + (5.7 if hard else 3.2)*hill(33,21,30,11)
                      - (1.7+1.9*age)*hill(31,-12-age*3,21,5)
                      + (1.7+1.9*age)*hill(29,-9-age*3,18,4))
            cheekbone = (cheek*hill(46,-27-9*age,31,25)
                         + (2.1+zygoma)*hill(63,-16,20,16)
                         - (2.8 if hard else .71)*hill(60,-55,23,21)
                         - (1.4+age*2.7)*hill(35,-57,8,13))
            jawline = (5*hill(0,-61,34,19)+1.4*hill(5,-52,3.6,7)
                       + 3.6*hill(20,-68,20,25) - 2.4*hill(29,-62,6,6)
                       + (5.35+projection)*hill(0,-94-length,26+chin,15)
                       - (2.15 if hard else 1.48)*hill(0,-81,23,7.2)
                       - (1.25+age*3.2)*hill(23-.48*(y+43),-53,4.2,15)
                       + (1.6 if role in ("lea","courier") else .3)*hill(17,-67,17,14))
            relief = nose + socket + cheekbone + jawline
            z = side - (front + side + relief)*max(0, 1-abs(sin(a))**side_power)**.46
            row.append((x, y, z))
        row.extend((center+width*sin(a),y,side-(back-side)*cos(a)) for a in rear)
        rings.append(row)
    # Turn the underside of the chin in towards the neck. The last ring is
    # inside the neck even when the head turns.
    rings.insert(0, [(x*.55,-106-length,-36+.2*(z+74)) for x,_,z in rings[0]])
    start = len(mesh.pos)
    mesh.patch(_metres(rings), m.SKIN, JOINT, wrap=True)
    if detail==2:
        # Blur the bridge and alar transitions within a single patch of skin.
        # Keep the underside of each nostril and its lip in sharper relief.
        normals = np.array(mesh.normal[start:]).reshape(-1,len(rings[0]),3)
        grid = np.array(rings)
        x,y = grid[:,:,0:1],grid[:,:,1:2]
        blend = .62*np.exp(-(x/22)**2-((y+12)/35)**4)
        blend *= 1/(1+np.exp(-.6*(y+38)))
        for _ in range(2):
            toward = (.37*np.roll(normals,1,1)+.37*np.roll(normals,-1,1)
                      +.13*np.roll(normals,1,0)+.13*np.roll(normals,-1,0))
            normals = normals*(1-blend)+toward*blend
            normals /= np.linalg.norm(normals,axis=2,keepdims=True)
        mesh.normal[start:] = normals.reshape(-1,3)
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
        "lea": (19.9, 5.9, 4.08), "bay": (18.2, 4.45, 3.85),
        "niko": (24.2, 4.4, 3.74), "courier": (15.5, 4.8, 3.92),
        "crew": (18.8, 4.6, 3.28)}[role]
    def arc(u):
        arch = height*sin(pi*u**1.32) - 3.7*u**5
        lift = (1.82 if role=="lea" else 1.27)*s*(.22+u)
        return y0+arch-lift+.46*sin(8*u+s)
    steps = np.linspace(.016,.998,17 if detail==2 else 7)
    rows = []
    for r in ((-1,0,1) if detail==2 else (-1,1)):
        line = []
        for u in steps:
            w = thickness*(1-u**2.12)**.82*(1-exp(-20*u))**.54*(1+.06*sin(13*u+2*s))
            inner = 1.5*abs(r)*exp(-19*u)
            line.append(point(s*(11.7+51*u+inner),arc(u)+w*r,1.13+.92*(1-r*r)))
        rows.append(line)
    mesh.patch(_metres(rows), m.BROW, JOINT,
               lambda i,p: .73+.25*abs(i//len(steps)-1), reverse=s<0)
    if detail==2:
        _face_hair_uv(mesh,rows)
        for i in range(2,6):
            x = 13.3+i*1.47
            y = arc(.025*i)
            _stripe(mesh,point,[(s*(x-1.25),y+1.1+.36*i+.5*sin(i),.045),
                                (s*x,y+.5,.29),(s*(x+3.1),y-2.1,.10)],m.BROW,2.1)


def _eye(mesh, role, detail, point, s):
    # The portrait shader draws a moving iris directly on this curved white.
    # Mid-range pedestrians keep a static iris and one small catchlight.
    if not detail:
        _stripe(mesh,point,[(s*17,-1,.6),(s*35,1,4),(s*53,2,.5)],m.BROW,4)
        return
    female = role in ("lea","crew")
    h,depth = {"lea":(7.8,6.1),"bay":(7.1,5.35),"crew":(6.1,4.85),
               "niko":(6.7,5.0),"courier":(6.25,4.85)}[role]
    count = 15 if detail==2 else 7
    steps = np.linspace(-.997,.997,count)

    def edge(t, upper):
        lower = depth
        offset = h*(1-.21*t) if upper else -lower*(1+.16*t)
        asym = .21*s + (.62 if role=="lea" else -.32)*t
        lift = 1.37*m.smooth(.08,1,t) if role=="lea" else 0
        power = .93 if role=="lea" else .80
        return -.2+1.6*t+lift+(offset+asym)*(1-t*t)**power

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
    if detail==2:
        # Store the fraction from lower to upper lid for the lash shadow.
        _surface_uv(mesh,[(u,0.) for u in spans for _ in steps])
    if detail==1:
        _disc(mesh,eye,35*s,.85,7,min(7,.90*h),m.IRIS,1,7,.21)
        _disc(mesh,eye,35*s+2.3,3,1.65,1.5,m.GLINT,2.1,4)
    for upper in (False,True):
        if detail==2:
            # Rounded, bevelled upper lid and a low roll under the eye.
            rows = []
            for r, lift in ((0,.39),(.19,1.96),(.55,1.31),(1,-.59)):
                line = []
                for t in steps:
                    x = s*(35+18*t+2.8*r*t)
                    y = edge(t,upper)+(1-.72*t*t)*r*(7.1 if upper else -7.5)
                    inner = eye(s*(35+18*t),edge(t,upper),0)
                    outer = point(x,y)
                    z = outer[2]+(inner[2]-outer[2])*(1-r)-lift*(1-.58*t*t)
                    line.append((x,y,z))
                rows.append(line)
            mesh.patch(_metres(rows),SHADOW,JOINT,
                       lambda i,p: (.65,.86,.98,1)[i//count],reverse=(s<0)==upper)
            _soft_join(mesh, rows, point, (.28,.33,.62,.97) if upper else (.29,.51,.79,.98))
            if upper:
                _stripe(mesh,point,[(s*(35+19*t),edge(t,True)+6.8*(1-.65*t*t),
                                     .06+.42*(1-t*t)) for t in steps[1:-1]],m.SKIN,.93,.56)
            elif role in ("crew","niko","market"):
                _stripe(mesh,point,[(s*(36+21*t),edge(t,False)-9*(1-.59*t*t),
                                     .07+.51*(1-t*t)) for t in steps[2:-1]],m.SKIN,.8,.71)
        lines = []
        for f in (-.22,.78):
            line = []
            for t in steps:
                width = ((2.34 if female else 1.41) if upper else .51)
                width *= (.08+.79*(1-t*t)+(.91 if upper else .53)*max(0,t))
                line.append(lid(t,upper,width*f,3.55 if upper else 1.41))
            if upper:
                line.append(point(s*(58.6 if female else 55),(5.8 if role=='lea' else 3.7)+f*.23,2))
            lines.append(line)
        mesh.patch(_metres(lines),m.LASH,JOINT,reverse=s<0)
    if detail==2:
        # Individual lashes follow the lid at the root and curve upwards,
        # tapering to a much finer tip at the outer corner.
        for t in ((-.36,-.16,.06,.24,.39,.49,.58,.65,.71,.77,.82,.87,.92)
                  if female else (.26,.45,.61,.72,.84)):
            base = np.array(lid(t,True,.55,3.55))
            length = (4.40 if female else 2.45)*(.80+.36*t+.14*cos(46*t))
            bend = .16+.71*t
            mesh.patch(_metres([[base+[s*(r*width+length*bend*u**1.45),length*u,-depth]
                                 for r in (-1,1)] for u,width,depth in
                                [(0,.42,.09),(.49,.26,1.68),(1,.048,2.28)]]),
                       m.LASH,JOINT,reverse=s<0)
    _arch(mesh,point,role,detail,s)


def _lips(mesh, role, detail, point):
    # Both lips and the inner seam share vertices along their borders.
    # The expression shader can separate these edges without cracks.
    fullness = {"lea":1.30,"bay":1.04,"niko":.98,"crew":.91,"courier":1.19,"market":.87}[role]
    steps = np.linspace(-.995,.995,21 if detail==2 else 9)
    seam = []
    for sign in (-1,1):
        rows = []
        for f in ((0,.26,.61,.90,1) if detail==2 else (0,.55,1)):
            row = []
            for t in steps:
                w = 1-t*t
                height = (8.63*w**1.15 if sign<0 else
                          (5.02+2.26*exp(-((abs(t)-.27)/.19)**2))*w**1.04)
                height *= 1+.075*t+.034*cos(11*t+sign)
                y = -64+2*t*t-.9*t+sign*(.09+.5*w+height*f*fullness)
                # Separate the soft roll below from the peaks of the upper lip.
                peak = (3.12-.43*t*t if sign<0 else
                        2.21+.84*exp(-((abs(t)-.28)/.21)**2))
                lift = .64+w*(2.62*(1-f)+peak*sin(f*pi))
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
            x = .7+(31 if top else 26)*t
            w = (4.15 if top else 2.2)*(.62+.42*sin(pi*t))*(1-.21*t)
            w *= (1-.76*t**9)*(1+.12*cos(16*t+s))
            y = -51.6-7.9*t*t+.48*sin(4*pi*t)+w*r*(1+.11*cos(29*t+s))
            line.append(point(s*x,y,.79+.69*(1-r*r)))
        rows.append(line)
    mesh.patch(_metres(rows),m.BROW,JOINT,lambda i,p:.89+.11*abs(i//len(steps)-1),
               reverse=s<0)
    if detail==2:
        _face_hair_uv(mesh,rows)
        for j in range(7):
            x = 3.3+j*3.5
            y = -50-.16*x+.63*sin(2.42*j)
            _stripe(mesh,point,[(s*x,y+1.3,.055),(s*(x+1.7),y,.19),
                                (s*(x+4.3),y-2,.06)],m.BROW,1.36)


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
        cols = np.linspace(-1,1,19 if detail==2 else 6)
        length = 4 if role=="courier" else 1.7
        rows = [[(x*20,_jaw_height(role,-106),-59+7*x*x) for x in cols],
                [(x*21,_jaw_height(role,-110)-length+5*x*x,-89+16*x*x) for x in cols]]
        for y,r,h in [(-107,24,2.5),(-102,28,2.6),(-95,30,2.35),(-88,28,2.2),(-84,25,1.8)]:
            row = []
            for x in cols:
                # The stubble tapers into the jaw, with a higher central patch.
                edge = .48*cos(12*x)+.36*sin(24*x)+1.4*exp(-(x/.41)**2)-4.5*x*x
                y1 = _jaw_height(role,y+edge*((y+107)/23)**2)
                row.append(point(x*r,y1,h*(1-.17*x*x)+.17*sin(21*x)))
            rows.append(row)
        mesh.patch(_metres(rows),ROOT,JOINT,
                   lambda i,p: .77+.22*cos(240*p[0]+53*p[1])**2)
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
        _egg(mesh,(s*90,-19,-13),(4.6,15,8.5),m.SKIN,7,5,.60)
        _stroke(mesh,[(s*x,y,z) for x,y,z in [(84,-34,-20),(89,-23,-22),
                (91,-12,-20),(90,-3,-16),(87,3,-10),(89,2,-3),
                (93,-5,2),(95,-17,-1),(93,-24,-5),(87,-33,-9)]],
                [.86,2.1,2.55,2.8,2.8,2.7,2.7,2.6,2.2,.4],m.SKIN,5)
        _stroke(mesh,[(s*x,y,z) for x,y,z in [(92,-8,-14),(94,-14,-9),
                (94,-20,-11),(91,-24,-16),(92,-29,-14)]],
                [.5,1.9,1.8,1.7,.45],m.SKIN,5,.91)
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


def _curve(path, subdivide):
    # Interpolating cubic with a soft corner at the original control points.
    guide = np.array(path, dtype=float)
    if subdivide:
        # Densify only the exposed waves. Sample in chord length so an
        # abrupt change in control spacing does not put kinks in the tangents.
        chord = np.r_[0,np.cumsum(np.linalg.norm(np.diff(guide[:,:3],axis=0),axis=1))]
        velocity = np.gradient(guide,chord,axis=0)
        count = (len(guide)-1)*2+1+(int(subdivide)-1)
        samples = np.linspace(0,chord[-1],count)
        j = np.clip(np.searchsorted(chord,samples)-1,0,len(guide)-2)
        length = (chord[j+1]-chord[j])[:,None]
        t = (samples-chord[j])[:,None]/length
        guide = ((1+2*t)*(1-t)**2*guide[j]+(3-2*t)*t*t*guide[j+1]
                 + length*t*(1-t)*((1-t)*velocity[j]-t*velocity[j+1]))
        guide[:,3] = np.maximum(guide[:,3],.09)
    guide[1:-1] = .21*guide[:-2]+.58*guide[1:-1]+.21*guide[2:]
    return guide


def _card(mesh, path, width, shade=1, origin=(0,18,-8), loose=False):
    """A clipped strand strip. Follow the surface from root to tip, U across."""
    guide = np.asarray(path,dtype=float)
    if len(guide)>4:
        guide[1:-1] = .16*guide[:-2]+.68*guide[1:-1]+.16*guide[2:]
    lengths = np.r_[0,np.cumsum(np.linalg.norm(np.diff(guide,axis=0),axis=1))]
    v = lengths/lengths[-1]
    rows = []
    normals = []
    for i,center in enumerate(guide):
        tangent = m.norm(guide[min(i+1,len(guide)-1)]-guide[max(0,i-1)])
        radial = m.norm(center-origin)
        desired = np.cross(radial,tangent)
        if i==0:
            if np.linalg.norm(desired)<.08:
                desired = np.cross([0,1,0] if abs(tangent[1])<.9 else [1,0,0],tangent)
            side = m.norm(desired)
        else:
            side = m.norm(side-tangent*np.dot(side,tangent))
            if np.dot(side,desired)>.1:
                side = m.norm(.62*side+.38*desired)
        half = width*(.33+.21*sin(v[i]*pi)-.19*v[i]**4)
        rows.append([center+side*s*half for s in (-1,1)])
        # A soft radial normal lets the fine overlay follow the larger curls.
        n = m.norm(np.cross(tangent,side)+radial*.82)
        normals.extend((n,n))
    start = len(mesh.pos)
    mesh.patch(_metres(rows),STRANDS,JOINT,shade)
    mesh.normal[start:] = normals
    _surface_uv(mesh,[(u,t) for t in v for u in (0,1)])
    if loose:
        mesh.patch(_metres(rows),STRANDS,JOINT,shade,reverse=True)
        mesh.normal[start+len(normals):] = [-p for p in normals]
        _surface_uv(mesh,[(u,t) for t in v for u in (0,1)])


def _lock(mesh, path, detail, shade=1, slot=m.HAIR, flat=.56, accent=False, smooth=False):
    """Sweep a convex ribbon. Its narrow, shaded underside faces the scalp."""
    if detail<2:
        guide = np.array(path,dtype=float)[np.round(np.linspace(0,len(path)-1,(len(path)-1)//2+2)).astype(int)]
    else:
        guide = _curve(path,smooth)
    width = max(guide[:,3])
    # Wide crests, secondary curls and fine loose hairs need different edges.
    # Each tuple is across, height and transverse texture coordinate.
    if detail<2:
        profile = [(-1,0,0),(0,1,.5),(1,0,1),(0,-1,.5)]
    elif width<2.6:
        profile = [(-.93,-.42,.41),(0,1,.5),(.93,-.42,.59)]
    elif width<10:
        profile = [(-1,0,.24),(-.10,1,.48),(1,0,.76),(0,-.8,.51)]
    elif width<16:
        profile = [(-1,-.03,.12),(-.42,.89,.34),(.38,.95,.62),(1,0,.88),(.02,-.64,.52)]
    else:
        profile = [(-1,-.04,0),(-.65,.72,.19),(.03,1,.5),(.67,.61,.81),(1,-.05,1),(0,-.54,.5)]
    n = len(profile)
    if detail==2 and guide[-1,3]<6:
        guide[-1,3] = min(guide[-1,3],.24)
    rows, normals = [], []
    directions = np.diff(guide[:,:3],axis=0)
    lengths = np.linalg.norm(directions,axis=1)
    directions /= lengths[:,None]
    progress = np.r_[0,np.cumsum(lengths)]/sum(lengths)
    for i, (x,y,z,radius) in enumerate(guide):
        p = np.array([x,y,z])
        before, after = directions[max(0,i-1)],directions[min(i,len(directions)-1)]
        axis = m.norm(before+after)
        if i==0:
            up = m.norm(p-[0,25,-8])
            if abs(np.dot(axis,up))>.995:
                up = np.array([1.,0,0]) if abs(axis[0])<.9 else np.array([0,1.,0])
        up = m.norm(up-axis*np.dot(axis,up))
        across = np.cross(axis,up)
        # Tight turns compress the inside edge. Constrain it to the local
        # radius of curvature so the ribbon never folds over its own crest.
        curvature = (after-before)/max(1.,.5*(lengths[i-1]+lengths[min(i,len(lengths)-1)]))
        line, lights = [], []
        for u,v,_ in profile:
            offset = radius*(across*u+up*v*flat)
            offset /= max(1.,np.dot(offset,curvature)/.76)
            line.append(p+offset)
            lights.append(m.norm(across*u+up*v/flat))
        rows.append(line)
        normals.append(lights)
    def sheen(i,p):
        u = progress[i//n]
        edge = profile[i%n][1]
        return shade*(.66+.23*edge+.08*sin(pi*u)+(.12 if accent else 0)*edge)
    start = len(mesh.pos)
    mesh.patch(_metres(rows),slot,JOINT,sheen,wrap=True,reverse=True)
    if detail==2:
        _surface_uv(mesh, [(u,v) for v in progress for _,_,u in profile])
        # Area-weighting alone favours the broad panels next to a bend. Mix
        # in the transported normal to soften the joins and keep the flow.
        geometric = np.array(mesh.normal[start:]).reshape(-1,n,3)
        normals = .66*np.asarray(normals)+.34*geometric
        normals[1:-1] = .17*normals[:-2]+.66*normals[1:-1]+.17*normals[2:]
        normals /= np.maximum(1e-10,np.linalg.norm(normals,axis=2,keepdims=True))
        mesh.normal[start:] = normals.reshape(-1,3)
        # A lock carries a fine layer just above its convex ridge. Sample
        # short cropped wisps more sparsely than long facial tendrils.
        samples = np.rint(np.linspace(0,len(rows)-1,min(len(rows),15 if smooth else 8))).astype(int)
        overlay = []
        for i in samples:
            root = guide[i,:3]
            radial = m.norm(root-[0,21,-8])
            # Use a smooth support function instead of jumping to another
            # vertex when the ribbon turns through a right angle.
            weights = np.exp(np.dot(np.array(rows[i])-root,radial)*4/max(guide[i,3],.1))
            layer = np.average(rows[i],axis=0,weights=weights)
            overlay.append(layer+radial*(.44+1.1*progress[i]+.14*guide[i,3]))
        _card(mesh,overlay,min(21,4.7+width*.69),.76*shade)


def _wisp(mesh, path, width=1.5, shade=.92, smooth=False):
    """Isolate flyaways from the heavier solid hair beneath them."""
    guide = _curve([(*p,width) for p in path],smooth)[:,:3]
    _card(mesh,guide,3.8+width*2.9,.85*shade,loose=True)


def _scalp_strip(mesh, points, angles, heights):
    # One longitudinal seam down the nape. Share the normals on both sides.
    start = len(mesh.pos)
    mesh.patch(_metres(points),ROOT,JOINT)
    _surface_uv(mesh, [(.5+a/tau,v) for v in heights for a in angles])
    n = len(angles)
    for i in range(start,len(mesh.pos),n):
        mesh.normal[i] = mesh.normal[i+n-1] = m.norm(mesh.normal[i]+mesh.normal[i+n-1])


def _roots(mesh, role, scalp):
    # The hairline touches the actual forehead profile instead of the larger
    # volume of the hairstyle. Two bevels turn it from the skin to the crown.
    short = role in ("niko","courier")
    a = np.linspace(-pi,pi,41)
    angles = a-.31*np.sin(a)
    stations = np.array(_STATIONS)
    def root(a, dy, extra):
        end = scalp(a,1)
        front = m.smooth(-.32,.64,cos(a))
        peak = -5*exp(-((a+.07)/.14)**2) + 2.2*sin(13*a+.3)+1.4*cos(21*a-.8)
        y = end[1]+dy+peak*front
        width = np.interp(y,stations[:,0],stations[:,1])*_SCULPT[role][0]
        depth = np.interp(y,stations[:,0],stations[:,2])
        tuck = m.smooth(37,99,y)
        width *= 1-.22*tuck
        depth *= 1-.11*tuck
        gain = max(0,1-abs(sin(a))**2.18)**.46
        normal = np.array([sin(a),0,-cos(a)])
        seat = np.array([width*sin(a),y,-12-(depth-12)*gain])+normal*extra
        fall = end + [0,dy,0] + normal*(extra*.44)
        return seat*front + fall*(1-front)

    rows = [[root(a,dy,r) for a in angles] for dy,r in [(-2,-3.3),(1.2,1.3),(7,5.4)]]
    # The nape rolls under; the swept-back portion covers the occiput.
    for j,a in enumerate(angles):
        rows[0][j] -= (1-m.smooth(-.66,.35,cos(a)))*np.array([15*sin(a),-6,-15*cos(a)])
    steps = (.81,.64,.48,.31,.16,.001)
    rows.extend([[scalp(a,t) for a in angles] for t in steps])
    _scalp_strip(mesh,rows,angles,[0,.037,.093]+[1-t for t in steps])
    # Short growth pointing away from the part. Keep individual tips broken
    # up along the brow, denser at the temples.
    if role!="crew":
        for s in (-1,1):
            for i in range(7 if short else 5):
                a = s*(.037+.108*i)
                base = root(a,1.8,1.6)
                sweep = root(a+.09*s,6,6)
                top = root(a+.19*s,13,12)
                tip = root(a-.036*s,-1.7-1.6*sin(i*1.52),.68)
                _wisp(mesh,[top,sweep,base,tip],.64+.30*sin(4*i),.74)
    if role!="crew":
        # Baby hairs at the part and the temple grow out of the hairline;
        # their raised ends break the straight edge of the underlying shell.
        for s in (-1,1):
            for i in range(10):
                a = s*(.015+.125*i+.012*sin(3*i))
                bend = (.06+.07*sin(2*i+1))*s
                _card(mesh,[root(a,-3.3,.91),root(a+.3*bend,1.1,3.8),
                            root(a+.86*bend,7.3,8.2),root(a+bend,14,12.7)],
                      9.5+3*cos(i*7+s),.86)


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

    if detail==2:
        _roots(mesh,role,scalp)
        return scalp
    n, rows = [(10,4),(20,6)][detail]
    points = [[scalp(a,t) for a in np.arange(n)*tau/n] for t in np.linspace(1,0,rows)]
    points.insert(0,[p*.82+[0,7,-4] for p in points[0]])
    mesh.patch(_metres(points), ROOT if detail else m.HAIR, JOINT, wrap=True)
    return scalp


def _knot(mesh, center, outward, across, size, phase):
    """A cropped coil returning into the crown, with a tucked spiral tip."""
    first = m.norm(across-outward*np.dot(outward,across))
    du = first*cos(phase)+np.cross(outward,first)*sin(phase)
    dv = np.cross(outward,du)
    n = 6
    rows, lighting = [], []
    for r, lift, twist in [(.78,-.47,0),(1,.08,.23),(.93,.39,.61),
                           (.68,.61,.92),(.34,.71,1.18),(.007,.47,1.6)]:
        row = []
        for j in range(n):
            angle = tau*j/n+twist
            cross = du*cos(angle)+dv*sin(angle)
            sweep = 1.20*du*cos(angle)+.85*dv*sin(angle)
            reach = r*(1+.10*cos(3*angle+phase))
            line = center+size*(reach*sweep+lift*(outward+.51*du+.19*dv))
            row.append(line)
            lighting.append(m.norm((.4*r+.09)*cross+(.76+.32*lift)*outward))
        rows.append(row)
    start = len(mesh.pos)
    mesh.patch(_metres(rows),m.HAIR,JOINT,lambda i,p:
               (.47,.74,.85,.96,.81,.55)[i//n]*(.93+.07*cos(phase)),wrap=True,reverse=True)
    for i,light in enumerate(lighting):
        f = (.68,.35,.08,.02,0,0)[i//n]
        mesh.normal[start+i] = m.norm(f*mesh.normal[start+i]+(1-f)*light)
    _surface_uv(mesh, [(abs(1-2*c/n),v) for v in (0,.26,.56,.77,.93,1) for c in range(n)])
    _card(mesh,[center+size*(du*u+dv*v+outward*h) for u,v,h in
                [(-.75,-.4,.15),(-.61,-.58,.44),(-.39,-.64,.63),(-.07,-.60,.79),
                 (.25,-.42,.84),(.48,-.17,.85),(.58,.20,.79),(.5,.46,.66),
                 (.28,.61,.53)]],size*.78,.81)


def _coils(mesh, role, detail, scalp):
    courier = role=="courier"
    if not detail:
        _egg(mesh, (0,99,-12), (88,59,103), m.HAIR, 8, 4)
        return
    counts = (46 if courier else 48,) if detail==2 else (4,9,13)
    for k,count in enumerate(counts):
        for i in range(count):
            if detail==2:
                # A phyllotactic distribution avoids concentric rows even
                # when the head is seen in silhouette from across the street.
                a = 2.399963*i+.105*sin(i*1.35)
                t = ((i+.42)/count)**.52
            else:
                a = tau*(i+.48*k+.11*sin(i*2.4))/count
                t = (k+.74+.21*cos(i*4.8+k))/(len(counts)-.26)
            front = m.smooth(-.3,1,cos(a))
            sway = .72+.22*front
            factor = .73+.22*m.smooth(.12,.95,cos(a)) if courier else 1
            p = scalp(a,t*sway*factor)
            normal = m.norm(p-[0,14,-10])
            along = np.array([cos(a),0,sin(a)])
            size = (11.4 if courier else 14.2)*(1+.14*cos(9*a))
            size *= 1-.27*abs(sin(a))**4*t*t
            if detail==1:
                _egg(mesh,p,(size*1.35,size*1.3,size*1.35),m.HAIR,5,4)
            else:
                _knot(mesh,p,normal,along,size*(1.60+.14*sin(i*2.3)),7.3*a)
    if detail==2:
        for i in range(5):
            a = (i-2)*.49
            t = (.74 if courier else .82)-.058*cos(i*4.1)
            p = scalp(a,t)
            axis = m.norm(p-[0,14,-10])
            curl = np.array([cos(a),0,sin(a)])
            up = np.cross(curl,axis)
            _wisp(mesh,[p+curl*12-axis*6,p+axis*12+curl*11,p+axis*16+up*6,
                        p+axis*10+up*12-curl*7,p+up*7-curl*10-axis*7],1.28,smooth=True)


def _bun(mesh, detail):
    if detail==2:
        # The bun has a dark continuous underlayer. Every visible end of
        # the spiral folds into it before reaching the central knot.
        angles = np.linspace(-pi,pi,15)
        latitudes = np.linspace(-1.568,1.568,7)
        _scalp_strip(mesh, [[(21+73*cos(b)*sin(a),157+62*sin(b),57-71*cos(b)*cos(a))
                            for a in angles] for b in latitudes],angles,np.linspace(0,1,7))
        for i in range(8):
            path = []
            for t in np.linspace(0,1,11):
                a = tau*i/8+2.24*t+.24*sin(5*t+i)
                b = -1.05+2.46*t
                r = (77+6*sin(3*a+.4))*cos(b)
                w = 3+20*sin(pi*t)**.54
                path.append((20+r*sin(a),153+65*sin(b)+7*cos(2*a)-21*t**8,
                             57-r*cos(a),w))
            _lock(mesh,path,detail,.92+.08*sin(i*1.9),accent=i%3==0)
        _wisp(mesh,[(6,195,41),(5,219,23),(26,231,15),(60,225,12),
                    (79,202,9),(82,176,3),(72,155,0)],2.3,smooth=True)
        _wisp(mesh,[(-31,166,19),(-56,178,4),(-69,175,8),(-71,155,21),
                    (-60,143,39),(-37,136,54)],1.8,smooth=True)
        # A few fibres leave the gathered coil briefly before tucking back
        # under the bun. Starting inside the main volume keeps the roots hidden.
        _wisp(mesh,[(12,191,18),(14,212,15),(35,229,19),(59,224,27),
                    (73,205,34),(68,189,42)],1.32,smooth=3)
        _wisp(mesh,[(30,179,13),(52,194,0),(76,196,10),(91,181,31),
                    (91,161,49),(77,146,63)],1.78,smooth=3)
        _wisp(mesh,[(-12,187,27),(-19,209,24),(-15,223,38),(3,225,54),
                    (19,215,68),(26,199,66)],1.07,smooth=3)
    else:
        _egg(mesh,(17,159,68),(74,64,69),ROOT,(8,12)[detail],(4,5)[detail])
        if not detail:
            return
        for i in range(5):
            a = i*tau/5
            path = []
            for u in np.linspace(0,1,8):
                phi = a+(2.65+.78*cos(3*a))*u
                r = (73+8*cos(3*a))*sin(pi*u)**.54
                path.append((17+r*cos(phi),100+118*u+12*sin(a)+7*cos(2*phi),63+r*sin(phi),
                             4+21*sin(pi*u)**.4))
            _lock(mesh,path,detail,.96 if i%2 else .81,accent=i%2==0)
    _stroke(mesh,[(42,143,-64),(52,139,-68),(74,126,-67),(86,114,-54)],
            [3.7,4.6,4.6,3.8],GOLD,7 if detail==2 else 4)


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
    if detail==2:
        angles = np.linspace(-pi,pi,14)
        _scalp_strip(mesh, [[(54*cos(b)*sin(a),-68+49*sin(b),112-56*cos(b)*cos(a))
                            for a in angles] for b in np.linspace(-1.568,1.568,6)],
                      angles,np.linspace(0,1,6))
    else:
        _egg(mesh,(0,-68,112),(54,49,56),ROOT,(7,9)[detail])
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
                     (84*s,-59,-73,2), (77*s,-65,-63,.3)],detail,accent=True,smooth=True)
    if detail == 2:
        for s in (-1,1):
            _wisp(mesh,[(s*x,y,z) for x,y,z in [(51,43,-88),(69,29,-91),
                  (86,15,-81),(83,-5,-73),(76,-25,-73),(92,-42,-79),(95,-52,-71)]],
                  1.26,smooth=True)
            _wisp(mesh,[(s*x,y,z) for x,y,z in [(74,21,-45),(89,10,-43),(97,-6,-37),
                  (92,-22,-35),(78,-28,-29)]],1.7)
            _wisp(mesh,[(s*x,y,z) for x,y,z in [(22,-35,96),(55,-29,115),(69,-47,148),
                  (65,-74,162),(48,-87,154),(39,-105,133),(53,-117,110)]],1.86,smooth=True)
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
    n = 9 if detail==2 else 7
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
        edge = 1.17 if lea else .72
        a = edge+i*(tau-2*edge)/(n-1)
        path = []
        sign = 1 if a<pi else -1
        for u in np.linspace(0,1,8):
            phase = sin(a*5+u*tau)
            b = a + sign*(-.52*(1-u)+.11*phase)
            t = .19 + u*.80
            p = scalp(b,t,4+5*phase)
            if lea:
                # Sweep in towards the ear, then bury the end under the tie.
                p -= np.array([sin(a),-.21,-cos(a)])*23*u**4
                p[1] += 13*u**5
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
        rise = 0 if s==1 else -8
        def fore(curve, slot=m.HAIR, accent=False, smooth=False):
            _lock(mesh, [(s*x,y+rise,z,r) for x,y,z,r in curve],
                  detail,slot=slot,accent=accent,smooth=smooth)
        extra = 5 if bay or lea else True
        fore([(-5,98,-46,8),(20,119,-82,22),(49,110,-102,28),
              (61,79,-110,26),(74,60,-99,20),(98,61,-80,15),
              (109,80,-62,9),(96,97,-37,3),(66,101,-30,.2)],accent=True,smooth=extra)
        fore([(-4,82,-84,1),(4,95,-105,13),(25,101,-119,20),
              (43,83,-123,21),(46,58,-117,17),(68,43,-105,17),
              (84,37,-81,19),(88,39,-60,17),(84,37,-41,12),
              (68,28,-19,1)],accent=True,smooth=extra)
        if detail==2:
            def stray(points, width, smooth=False):
                _wisp(mesh,[(s*x,y+rise,z) for x,y,z in points],width,smooth=smooth)
            # A split at the part, then individual strands slip past the
            # main wave and sweep back behind the tops of the ears.
            stray([(-1,81,-84),(4,90,-114),(17,104,-127),(35,101,-128),
                   (48,76,-121),(51,63,-115),(64,44,-105)],2.3,True)
            stray([(50,79,-116),(60,58,-116),(73,46,-113),(86,38,-96),
                   (88,23,-81),(79,8,-66),(73,-7,-43)],1.9,True)
            stray([(74,51,-88),(84,30,-72),(85,15,-53),(81,2,-38),
                   (78,-12,-30)],1.15)
            stray([(86,51,-81),(109,54,-75),(119,66,-61),(114,87,-46),
                   (92,99,-38),(77,86,-32)],1.52,True)
            if bay or lea:
                # Finer sideburns taper into the skin immediately in front
                # of the helix, below the wider locks swept over the ear.
                stray([(87,31,-50),(88,17,-53),(85,6,-49),
                       (82,-4,-41),(79,-15,-31)],2.28,True)
                stray([(87,29,-34),(90,13,-41),(84,-1,-37),
                       (83,-10,-27),(81,-18,-25)],1.86)
                stray([(16,94,-74),(17,123,-90),(35,136,-99),
                       (66,123,-95),(76,100,-108),(95,75,-90)],.76,True)
                stray([(31,80,-126),(47,64,-133),(61,48,-124),
                       (87,43,-103),(97,53,-76),(96,69,-59),(76,78,-50)],1.13,True)
                stray([(90,83,-37),(110,65,-40),(117,34,-39),(108,19,-61),
                       (92,17,-83),(87,26,-92),(79,34,-92)],.90,True)
                stray([(66,57,-100),(77,40,-101),(83,23,-91),
                       (94,8,-66),(92,-3,-56),(86,-12,-46)],.81)
        if lea:
            fore([(44,69,-109,8),(57,41,-112,11),(77,30,-101,10),
                  (82,6,-86,9),(72,-16,-77,7),(70,-35,-82,5.4),
                  (82,-56,-94,4.8),(84,-74,-95,3.9),(73,-90,-87,2.7),
                  (73,-105,-81,1.17),(86,-119+s*8,-83,.12)],smooth=True)
            if detail==2:
                stray([(72,29,-100),(86,12,-92),(83,-6,-89),(74,-27,-81),
                       (80,-44,-91),(89,-67,-91),(86,-84,-87),(71,-99,-82)],1.19,True)
                stray([(78,27,-88),(78,4,-86),(67,-14,-83),(72,-34,-83),
                       (84,-60,-96),(79,-81,-96),(71,-87,-91)],.85,True)
                stray([(68,47,63),(92,20,61),(100,-11,52),(91,-37,47),
                       (77,-54,51),(81,-66,66)],1.6,True)
                fore([(40,138,26,2),(66,159,27,4),(79,157,42,4),
                      (81,145,54,2),(75,119,46,1),(66,109,32,.18)])
        elif not bay:
            fore([(44,62,-104,12),(69,49,-106,20),(90,33,-99,19),
                  (101,9,-80,15),(87,-13,-69,11),(95,-38,-61,7),
                  (113,-46,-46,3),(124,-29,-29,.32)],smooth=True)
        if detail == 2 and not lea:
            fore([(37,124,-40,6), (68,112,-65,16), (83,90,-69,17),
                  (96,83,-57,16), (111,91,-44,7), (105,108,-32,.5)])
    if bay:
        _lock(mesh, [(-42,104,-53,7),(-30,132,-84,21),(4,127,-116,27),
                     (20,94,-132,25),(12,64,-142,19),(0,47,-136,13),
                     (8,33,-130,7),(23,33,-125,3),(33,45,-118,.20)],
              detail,accent=True,smooth=True)
        if detail==2:
            _wisp(mesh,[(-39,124,-65),(-20,146,-81),(12,139,-114),(35,111,-133),
                        (31,78,-143),(14,58,-149),(1,41,-143),(16,28,-132)],2.1,smooth=True)
            _wisp(mesh,[(15,111,-124),(13,85,-152),(-5,63,-152),(-7,45,-147),
                        (6,36,-140),(17,38,-130)],1.61,smooth=True)
            for s in (-1,1):
                _wisp(mesh,[(s*x,y,z) for x,y,z in [(61,74,99),(93,61,97),
                      (110,57,79),(116,72,61),(102,93,59),(88,89,61)]],2.08,smooth=True)
                _wisp(mesh,[(s*x,y,z) for x,y,z in [(46,37,110),(75,13,113),
                      (88,3,101),(103,6,80),(109,21,66),(102,35,54)]],1.4)
    if detail == 2 and not lea:
        for s in (-1,1):
            _lock(mesh, [(s*31,101,-72,5), (s*41,117,-107,6), (s*68,110,-102,4),
                         (s*82,91,-108,2.4), (s*88,66,-102,.24)], detail)


def _tangents(mesh):
    """Follow increasing strand V in the head's rest space.

    Both halves of a lock use mirrored U. Correct their signs independently
    before averaging at shared vertices, then project onto the shading plane.
    """
    triangles = np.asarray(mesh.index).reshape(-1,3)
    points = np.asarray(mesh.pos)
    uv = np.mod(np.asarray(mesh.rig)*16,1)
    a,b,c = triangles.T
    du,dv = (uv[b]-uv[a]).T
    eu,ev = (uv[c]-uv[a]).T
    sign = np.sign(du*ev-eu*dv)
    along = ((points[c]-points[a])*du[:,None]-(points[b]-points[a])*eu[:,None])
    along *= sign[:,None]/np.maximum(1e-12,np.linalg.norm(along,axis=1,keepdims=True))
    tangent = np.zeros_like(points)
    for indices in (a,b,c):
        np.add.at(tangent,indices,along)
    normals = np.asarray(mesh.normal)
    tangent -= normals*np.sum(normals*tangent,axis=1,keepdims=True)
    missing = np.linalg.norm(tangent,axis=1)<1e-6
    reference = np.zeros_like(points)
    reference[:,1] = 1.
    reference[abs(normals[:,1])>.92] = [1.,0,0]
    tangent[missing] = np.cross(normals[missing],reference[missing])
    tangent /= np.linalg.norm(tangent,axis=1,keepdims=True)
    mesh.tangent = np.column_stack((tangent,np.ones(len(points))))


def hair(role, detail):
    mesh = m.Mesh(("Far","Mid","")[detail]+"Hair"+role.title())
    scalp = _cap(mesh, role, detail)
    if role in ("niko", "courier"):
        _coils(mesh, role, detail, scalp)
    elif role == "crew":
        _helmet(mesh, detail)
    else:
        _waves(mesh, role, detail, scalp)
    if detail==2:
        _tangents(mesh)
    return mesh
