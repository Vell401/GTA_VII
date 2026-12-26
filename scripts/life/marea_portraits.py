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
    (-74, 61.5, 111, 55), (-65, 66.7, 113, 63), (-57, 70.7, 114, 70),
    (-50, 74, 114, 75), (-45, 76.2, 114, 79), (-42, 77.5, 114, 81),
    (-39, 78.7, 114, 83), (-35, 80.2, 114, 86), (-31, 81.5, 114, 88),
    (-25, 83, 115, 91), (-17, 85, 115, 94), (-10, 86, 114, 96),
    (-4, 86, 113, 97), (3, 85, 113, 98), (10, 85, 114, 98),
    (17, 86, 116, 99), (25, 87, 117, 99), (40, 88, 116, 97),
    (61, 87, 113, 94), (86, 80, 101, 82), (108, 65, 81, 64),
    (123, 43, 55, 42), (130, 8, 17, 7)]

# Width, chin, nasal bridge, tip projection, nose breadth, cheek volume.
_SCULPT = {
    "bay":     (1.00,  3, 16, 15,  .95, 6),
    "lea":     ( .98,  0, 11, 15, 1.03, 9),
    "niko":    ( .96,  4, 18, 17, 1.08, 7),
    "crew":    (1.03,  3, 11, 16, 1.13, 9),
    "courier": ( .96,  1,  9, 15, 1.26, 7),
    "market":  ( .97, -1, 17, 21,  .94, 5)}

# Individual bone landmarks. The distances are adjustments in millimetres
# to chin length, chin breadth, jaw angle, zygoma, chin projection, nasal tip.
_LANDMARKS = {
    "bay":     ( 2.7, 3.0,  2.9, 1.0, 3.4,  .1),
    "lea":     ( 1.3, 1.5,  -.5, 1.4, 2.6, .35),
    "niko":    ( 5.2, 1.0,  1.3, 3.1, 5.0,-2.3),
    "crew":    (-4.2, 2.2,  1.4,  .2, -.8, 2.6),
    "courier": ( 2.0,  .8, -1.8, 4.1, 2.9, 1.0),
    "market":  (-2.0, -.2, -2.4,  .7,-1.7,-3.3)}

# Independent profiles through nasion, zygomatic arch, mouth and jaw.
# Depth at the eye; position of the cheek pad; masseter; projection of the
# upper dentition; curvature of the bridge; height of the angle of the jaw.
_PLANES = {
    "bay":     (9.5, 54,-24, 2.8, 1.2, 1.8,  7),
    "lea":     (7.0, 42,-29, 1.7, 1.1,-1.1,  8),
    "niko":    (10., 56,-22, 1.1, 2.6, 3.2,  6),
    "crew":    (8.7, 46,-34, 3.2,  .5, -.8,  4),
    "courier": (9.1, 50,-24, 1.7, 5.2, -.7,  9),
    "market":  (10., 48,-39,  .6,-1.7, 2.5,  3)}


def _nose_shape(role, x, y):
    """Nasal ridge, lobule and alar wings, in front of the maxilla."""
    _,_,bridge,tip,breadth,_ = _SCULPT[role]
    tip_y = _LANDMARKS[role][-1]
    u = abs(x-.62*sin(.086*y))/breadth
    dy = y+36-tip_y
    # The upper cartilage narrows below the glabella. The tip has a broad
    # dome and a tight return to the septum, with a notch at each nostril.
    taper = 1-m.smooth(29,48,-y)
    ridge = (bridge*exp(-((y+16)/31)**2)
             + _PLANES[role][5]*exp(-((y+17)/12)**2))
    ridge *= taper*exp(-(u/(12.1+3.1*m.smooth(6,31,-y)))**2)
    dome = tip*1.04*exp(-((u/12.3)**2.42+abs((dy+.6)/(14.0 if dy>0 else 10.1))**2.5))
    wing = 13.7*exp(-((u-15.35)/5.6)**2-((dy+2.3)/7.4)**2)
    septum = 4.5*exp(-(u/5.6)**2-((dy+7.9)/5.5)**2)
    alar_groove = 3.2*exp(-((u-20.8)/3.9)**2-((dy+2.2)/6.8)**2)
    nostril = 4.8*exp(-((u-10.4)/4.4)**2-((dy+6.9)/3.1)**2)
    return ridge+dome+wing+septum-alar_groove-nostril


def _jaw_height(role,y):
    return y-_LANDMARKS[role][0]*m.smooth(72,110,-y)


def _stubble(mesh, role, detail, grid, normals, angles, heights):
    """Follow the lower jaw from sideburn to sideburn on the cheek triangles."""
    if detail==1:
        # Match the sparse cheek spokes and rows exactly. Crossing one of
        # these large facets diagonally would bury the strip in the skin.
        side = abs(angles[1:-1,None]) / np.radians(66)
        edge = .06+.12*np.exp(-(side/.25)**2)+.55*side**3
        rows = grid[:4,1:len(angles)-1]+.88*normals[:4,1:len(angles)-1]
        rows[3] = rows[2]+edge*(rows[3]-rows[2])
        mesh.patch(_metres(rows),ROOT,JOINT,.96)
        return
    # Angle on the face, lower border under the chin, upper hairline.
    contour = np.array([(0,-110,-83), (7,-110,-84), (14,-110,-85), (22,-109,-86),
                        (31,-108,-85), (40,-107,-82), (49,-104,-79), (59,-100,-75),
                        (68,-94,-69), (76,-86,-60), (82,-74,-49), (86,-61,-37),
                        (89,-46,-22)])
    columns = range(1-len(contour),len(contour))
    rows = []
    surface = []
    for v in (0,.17,.34,.55,.80,1):
        row = []
        for u in columns:
            angle,bottom,top = contour[abs(u)]
            a = np.radians(angle)*np.sign(u)
            ripple = .57*sin(2.4*u)+.39*cos(4.65*u)
            y = _jaw_height(role,max(-110,bottom+(top-bottom)*v+ripple*(2*v-1)))
            i = max(0,np.searchsorted(heights,y)-1)
            j = np.searchsorted(angles,a)-1
            h = (y-heights[i])/(heights[i+1]-heights[i])
            w = (a-angles[j])/(angles[j+1]-angles[j])
            # Interpolate the same two triangles as Mesh.patch(). Offset
            # along the surface normal so the sides wrap under the mandible.
            weights = np.array([[max(0,1-h-w),min(w,1-h)],
                                [min(h,1-w),max(0,h+w-1)]])[:,:,None]
            p = (grid[i:i+2,j:j+2]*weights).sum(axis=(0,1))
            n = m.norm((normals[i:i+2,j:j+2]*weights).sum(axis=(0,1)))
            lift = .53+(.84 if role=="courier" else 1.11)*sin(pi*v)**.53
            lift += .43*exp(-(u/2.5)**2-((v-.49)/.27)**2)
            row.append(p+n*(lift+.12*ripple))
            surface.append(n)
        rows.append(row)
    mesh.patch(_metres(rows),ROOT,JOINT,lambda i,p: .90+.10*cos(240*p[0]+53*p[1])**2)
    mesh.normal[-len(surface):] = surface
    _face_hair_uv(mesh,rows)


def _skull(mesh, role, detail):
    scale, jaw, _, _, _, cheek = _SCULPT[role]
    length, chin, angle, zygoma, projection, _ = _LANDMARKS[role]
    eye_depth, cheek_x, cheek_y, masseter, dental, _, angle_y = _PLANES[role]
    hard = role in ("bay","niko","courier")
    age = {"crew": .6,"niko": .32,"market": 1}.get(role, 0)
    lead = detail==2 and role in ("bay","lea","niko")
    stations = ([0, 3, 7, 13, 19, 23, 26, 28],
                [0, 2, 4, 7, 9, 11, 13, 16, 19, 21, 23, 25, 27, 28],
                [i for i in range(len(_STATIONS)) if i not in (26,27)])[detail]
    # Concentrate the angular samples around the nose and lips.
    angles = ([0, 32, 63, 90], [0, 9, 19, 33, 48, 66, 90],
              [0, 3, 6, 9, 12, 15, 19, 23, 28, 34, 41, 49, 59, 70, 80, 90])[detail]
    if lead:
        angles = sorted(angles+[7.5,13.5])
    angles = np.radians([-a for a in angles[:0:-1]] + angles)
    rear = np.linspace(pi/2, 1.5*pi, (5, 9, 9)[detail])[1:-1]
    rings = []
    profile = [_STATIONS[i] for i in stations]
    if lead:
        # Only the close portrait spends extra loops on the wings of the
        # nose, the lower eyelid and the arc from the jaw to the chin.
        profile.extend([(-98.5,37.5,104.9,8),(-40.5,78.1,114,82),
                        (-36.8,79.55,114,84.6),(-13.5,85.6,114.6,95.3)])
        profile.sort()
    for y,width,front,back in profile:
        width = scale*width + jaw*exp(-((y+90)/28)**2)
        width += (chin*exp(-((y+105)/13)**2)+angle*exp(-((y+75)/24)**2)
                  + zygoma*exp(-((y+21)/21)**2)+2.2*age*exp(-((y+69)/16)**2))
        y = _jaw_height(role,y)
        # Tuck the hidden upper skull inside the close-cropped fades and the
        # inner liner of the hard hat, even on the sparse street profile.
        upper = m.smooth(37,99,y)
        width *= 1-.22*upper
        front *= 1-.11*upper
        back *= 1-.24*upper
        side = -12 - 61*m.smooth(52+angle,118+length,-y)
        # A broader mandibular plane on BAY and Nico, softer malar pads on
        # Lea. A small lateral shift keeps the bridge and chin off perfect symmetry.
        center = .94*exp(-((y+96)/18)**2)*(-1 if role in ("bay","lea") else 1)
        # Turn gradually from the broad malar pad towards the chin.
        side_power = 2.12+(.035 if hard else -.22)*m.smooth(42,91,-y)
        row = []
        for a in angles:
            x = center+width*sin(a)

            def hill(cx, cy, rx, ry):
                return exp(-((abs(x)-cx)/rx)**2-((y-cy)/ry)**2)

            # The tear trough slopes towards the cheek, while the orbital
            # ridge sweeps upwards towards the outer third of each brow.
            orbital_y = -11.9-.18*(abs(x)-23)-age*3
            socket = (-eye_depth*hill(36,1.3,22.5,12.8)
                      + (6.4 if hard else 4.0)*hill(33,19+.16*(abs(x)-31),29,10.5)
                      - (1.55+1.55*age)*hill(28,orbital_y,17,6.6)
                      + (2.96+1.7*age)*hill(35,orbital_y+4.4,19,5.2)
                      + 2.2*hill(16,-11,8,19)-2.4*hill(69,14,16,19))
            cheekbone = (cheek*hill(cheek_x,cheek_y,26,22)
                         + (2.6+zygoma)*hill(63,-18,20,17)
                         - (2.6 if hard else 1.2)*hill(59,-52,22,22)
                         + masseter*hill(55,-72,17,22)
                         + (3.4+1.4*age)*hill(41,-46,17,16)
                         - (1.3+age*2.0)*hill(34,-62,7.3,14))
            # Two columns of the philtrum, the canine eminences and the
            # incisor arc form the platform underneath the moving lips.
            maxilla = ((4.8+dental)*hill(0,-63,31,19)
                       + 2.15*hill(5.2,-52,3.7,7.8) - .85*hill(0,-53,3.3,7.6)
                       + 4.3*hill(18,-58,11,19) - 3.5*hill(31,-60,6.7,6.2)
                       - (1.5+age*3.5)*hill(22-.45*(y+43),-52,4.6,14))
            jawline = (3.4*hill(21,-72,22,17)
                       + (6.3+projection)*hill(0,-95-length,25+chin,16)
                       - (2.8 if hard else 1.84)*hill(0,-81,21,6.8)
                       + 1.2*hill(13,-91,12,10)-.94*hill(0,-79,6,4.8))
            relief = _nose_shape(role,x,y)+socket+cheekbone+maxilla+jawline
            z = side - (front + side + relief)*max(0, 1-abs(sin(a))**side_power)**.46
            row.append((x, y, z))
        row.extend((center+width*sin(a),y,side-(back-side)*cos(a)) for a in rear)
        rings.append(row)
    # Turn the underside of the chin in towards the neck. The last ring is
    # inside the neck even when the head turns.
    rings.insert(0, [(x*.55,-106-length,-36+.2*(z+74)) for x,_,z in rings[0]])
    # Preserve the undisturbed surface as the fitting reference for lips,
    # nostrils, stubble and lids. On the rendered mesh carve the oral cavity
    # and sweep the back of the jaw towards the ear, clear of the lip loops.
    grid = np.array(rings)
    x,y,z = grid.transpose(2,0,1)
    lateral = np.clip((np.abs(x)-31)/42,0,1)
    y += .67*angle_y*lateral*lateral*(3-2*lateral)*np.exp(-((y+81)/30)**2)
    # Round off the underside of the mandible into the throat. Keep the
    # lip platform, chin tip and temples on their original landmarks.
    y -= 6.3*np.exp(-((y+85)/25)**2-((z+31)/43)**2)
    start = len(mesh.pos)
    mesh.patch(_metres(grid),m.SKIN,JOINT,wrap=True)
    if detail==2:
        # Bake skin normals on the continuous face. The inside of the
        # mouth is inset afterwards, so its sides cannot shade the philtrum.
        normals = np.array(mesh.normal[start:]).reshape(-1,len(rings[0]),3)
        blend = .49*np.exp(-(x/16)**2-((y+13)/34)**4)
        blend += .28*np.exp(-(x/25)**2-((y+93)/16)**2)
        blend += .58*np.exp(-((np.abs(x)-54)/28)**2-((y+55)/43)**2)
        blend += .35*np.exp(-((np.abs(x)-36)/20)**2-((y+16)/15)**2)
        blend = np.minimum(.80,blend)[:,:,None]
        for _ in range(3):
            toward = (.37*np.roll(normals,1,1)+.37*np.roll(normals,-1,1)
                      +.13*np.roll(normals,1,0)+.13*np.roll(normals,-1,0))
            normals = normals*(1-blend)+toward*blend
            normals /= np.linalg.norm(normals,axis=2,keepdims=True)
        mesh.normal[start:] = normals.reshape(-1,3)
        z += 11.6*np.exp(-(x/22.5)**4-((y+64)/5.9)**4)*(z < -85)
        mesh.pos[start:] = _metres(grid).reshape(-1,3)
    # Sample the actual exported triangles. This keeps small freckles and
    # eyebrows seated on the coarser cheeks as well as on the close portrait.
    rows = np.array(rings)[1:, :len(angles)]
    heights = rows[:, 0, 1].tolist()
    if detail and role in ("niko","courier"):
        surface = np.array(mesh.normal[start:]).reshape(grid.shape)
        _stubble(mesh,role,detail,grid[1:],surface[1:],angles,heights)

    def point(x, y, lift=0, follow=0):
        i = min(len(rows)-2, max(0, np.searchsorted(heights, y)-1))
        v = (y-heights[i])/(heights[i+1]-heights[i])
        a, b = rows[i], rows[i+1]
        if follow:
            # Fit the outer vermilion border against the inset mesh too.
            a,b = (1-follow)*rows[i:i+2]+follow*grid[i+1:i+3,:len(angles)]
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
        "lea": (19.1, 6.7, 4.34), "bay": (17.7, 4.63, 3.84),
        "niko": (23.7, 5.3, 3.70), "courier": (16.2, 5.4, 4.05),
        "crew": (18.1, 4.7, 3.61)}[role]
    def arc(u):
        arch = height*sin(pi*u**1.49) - 3.2*u**4
        lift = (2.1 if role=="lea" else 1.4)*s*(.32+u)
        return y0+arch-lift+.62*sin(8*u+s)
    steps = np.linspace(.016,.998,17 if detail==2 else 7)
    rows = []
    for r in ((-1,0,1) if detail==2 else (-1,1)):
        line = []
        for u in steps:
            w = thickness*(1-u**2.65)**.92*(1-exp(-19*u))**.63*(1+.085*sin(13*u+2*s))
            inner = 1.9*abs(r)*exp(-19*u)
            lift = .75+.69*(1-r*r) if detail==2 else 1.89
            line.append(point(s*(11.2+51*u+inner),arc(u)+w*r,lift))
        rows.append(line)
    mesh.patch(_metres(rows), m.BROW, JOINT,
               lambda i,p: .73+.25*abs(i//len(steps)-1), reverse=s<0)
    if detail==2:
        _face_hair_uv(mesh,rows)
        _soft_join(mesh,rows,point,(.93,.62,.97))
        for i in range(2,6):
            x = 9.5+i*1.61
            y = arc(.027*i)
            _stripe(mesh,point,[(s*(x-.85),y+2.7+.23*i+.51*sin(i),.04),
                                (s*x,y+.5,.32),(s*(x+3.7),y-1.65,.11)],m.BROW,1.63)


def _eye(mesh, role, detail, point, s):
    # The portrait shader draws a moving iris directly on this curved white.
    # Mid-range pedestrians keep a static iris and one small catchlight.
    if not detail:
        _stripe(mesh,point,[(s*17,-1,.6),(s*35,1,4),(s*53,2,.5)],m.BROW,4)
        return
    female = role in ("lea","crew")
    h,depth = {"lea":(8.2,5.3),"bay":(7.1,5.20),"crew":(6.1,4.85),
               "niko":(6.7,5.0),"courier":(6.25,4.85)}[role]
    count = 15 if detail==2 else 7
    steps = np.linspace(-.997,.997,count)
    tilt = {"lea":1.85,"bay":1.3,"crew":.75,"niko":1.15,"courier":2.35}[role]

    def edge(t, upper):
        offset = h*(1-.18*t) if upper else -depth*(1+.23*t)
        asym = .31*s + (.64 if role=="lea" else -.25)*t
        lift = 1.31*m.smooth(.08,1,t) if role=="lea" else 0
        power = .84 if upper else .92
        return -.19+tilt*t+lift+(offset+asym)*(1-t*t)**power

    # A single curved lens spans the canthi, independent of the planes of
    # the nose and the orbit below. All four eyelid edges share this lens.
    inner_z = point(s*17,edge(-1,True),1.02)[2]
    outer_z = point(s*53,edge(1,True),1.02)[2]
    def eye(x, y, lift):
        t = (x*s-35)/18
        arc = (7.64-.030*(y-.64)**2)*max(0,1-t*t)
        lens = inner_z+(outer_z-inner_z)*(.5+.5*t)-arc
        return x,y,min(lens,point(x,y,.76)[2])-lift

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
            # End in the surrounding skin. The upper fold turns inwards
            # below the brow while the lower roll spreads over the cheek.
            rows = []
            bands = (0,.12,.39,.72,1)
            lifts = (.21,1.5,1.69,.13,-.76) if upper else (.22,.94,.83,-.45,-1.25)
            for r, lift in zip(bands,lifts):
                line = []
                for t in steps:
                    x = s*(35+18*t+3.3*r*t)
                    y = edge(t,upper)+(1-.73*t*t)*r*(8.4 if upper else -7.3)
                    inner = eye(s*(35+18*t),edge(t,upper),0)
                    outer = point(x,y)
                    z = outer[2]+(inner[2]-outer[2])*(1-r)**1.38-lift*(1-.65*t*t)
                    line.append((x,y,z))
                rows.append(line)
            mesh.patch(_metres(rows),SHADOW,JOINT,
                       lambda i,p: (.65,.76,.87,.97,1)[i//count],reverse=(s<0)==upper)
            _soft_join(mesh,rows,point,(.21,.36,.55,.83,.99) if upper else (.26,.48,.74,.92,.99))
            if not upper and role in ("crew","niko"):
                _stripe(mesh,point,[(s*(36+21*t),edge(t,False)-9*(1-.59*t*t),
                                     .07+.51*(1-t*t)) for t in steps[2:-1]],m.SKIN,.8,.71)
        lines = []
        for f in (-.22,.78):
            line = []
            for t in steps:
                width = ((2.47 if female else 1.52) if upper else .38)
                width *= (.08+.79*(1-t*t)+(.91 if upper else .53)*max(0,t))
                line.append(lid(t,upper,width*f,2.34 if upper else .63))
            if upper:
                line.append(point(s*(58.6 if female else 55),(5.8 if role=='lea' else 3.7)+f*.23,2))
            lines.append(line)
        mesh.patch(_metres(lines),m.LASH,JOINT,reverse=s<0)
    if detail==2:
        # Individual lashes follow the lid at the root and curve upwards,
        # tapering to a much finer tip at the outer corner.
        for t in ((-.36,-.16,.06,.24,.39,.49,.58,.65,.71,.77,.82,.87,.92)
                  if female else (.26,.45,.61,.72,.84)):
            base = np.array(lid(t,True,.44,2.35))
            length = (4.40 if female else 2.45)*(.80+.36*t+.14*cos(46*t))
            bend = .16+.71*t
            mesh.patch(_metres([[base+[s*(r*width+length*bend*u**1.45),length*u,-depth]
                                 for r in (-1,1)] for u,width,depth in
                                [(0,.42,.09),(.49,.26,1.68),(1,.048,2.28)]]),
                       m.LASH,JOINT,reverse=s<0)
    _arch(mesh,point,role,detail,s)


def _lips(mesh, role, detail, point):
    # Each vermilion border rolls in towards a shared, recessed mouth.
    # The edge positions on the last row of the cavity and the lips must
    # stay identical at every corner, including in an open-jaw pose.
    fullness, bow, depth = {
        "lea": (1.29,1.53,1.01), "bay": (1.00,1.27,.97),
        "niko": (.97,1.37,.93), "crew": (.92,1.26,.83),
        "courier": (1.31,1.53,1.14), "market": (.82,1.32,.82)}[role]
    steps = np.linspace(-.995,.995,21 if detail==2 else 9)
    span = 31 if role=="lea" else 29
    bands = (0,.21,.53,.85,1) if detail==2 else (0,.55,1)
    across = (steps-steps[0])/(steps[-1]-steps[0])
    seam = []
    for sign in (-1,1):
        rows = []
        for f in bands:
            row = []
            for t in steps:
                w = 1-t*t
                peak = exp(-((abs(t)-.245)/.196)**2)
                height = (8.65*w**1.01*(1-.047*cos(t*9)) if sign<0
                          else (5.15+bow*peak)*w**.88)
                height *= 1+.082*t+.033*cos(11*t+sign)
                # The upper lip's small central tubercle presses onto the
                # lower roll. Keep the seam on opposite sides of its rig line.
                notch = .76*w*(exp(-(t/.21)**2)-.5*peak)
                curve = 2*t*t-.9*t+(1.45*t**4 if role=="lea" else 0)
                y = -64+curve+sign*(.09+.51*w+height*f*fullness)-notch
                roll = (3.19-.5*t*t if sign<0 else 2.37+.65*peak)
                follow = m.smooth(.73,1,f) if detail==2 else 0
                lift = .53+w*(2.18*(1-f)+depth*roll*sin(pi*f)**.9)-1.44*follow**2
                row.append(point(span*t,y,lift,follow))
            rows.append(row)
        mesh.patch(_metres(rows),m.LIP if sign>0 else LOWER_LIP,JOINT,
                   lambda i,p: .62+.36*sin(pi*(.16+.63*bands[i//len(steps)])),
                   reverse=sign<0)
        if detail==2:
            _surface_uv(mesh,[(u,f) for f in bands for u in across])
            _soft_join(mesh,rows,point,(.02,.08,.15,.46,.91))
        seam.append(rows[0])
    if detail!=2:
        mesh.patch(_metres(seam),CHARCOAL,JOINT,.74)
        return
    # UV2.y is the local fraction of jaw motion. The inner rolls pull apart
    # with their own lip first, then the recessed floor between them opens.
    spans = ((1,.86,.65,.30,.14,0) if role in ("bay","lea","niko") else
             (1,.72,.28,0))
    cavity = []
    for v in spans:
        row = []
        for t,lower,upper in zip(steps,seam[0],seam[1]):
            x,y,z = np.array(lower)*v+np.array(upper)*(1-v)
            recess = min(1.,(min(v,1-v)/.34)**1.4)
            z += 6.7*recess*(1-t*t)**1.48
            row.append((x,y,z))
        cavity.append(row)
    mesh.patch(_metres(cavity),CHARCOAL,JOINT,.74)
    _surface_uv(mesh,[(u,v) for v in spans for u in across])


def _nostril(mesh, point, role, detail, s):
    """Recessed aperture, thin reflected rim, and an alar fold on each side."""
    breadth = _SCULPT[role][4]
    base = -42.65+.70*_LANDMARKS[role][-1]-.19*s
    lead = role in ("lea","bay","niko")
    count = (12 if lead else 7) if detail==2 else 5
    steps = np.linspace(-.994,.994,count)
    def aperture(t, f):
        x = s*(10.3+4.15*t)*breadth
        y = base+.76*t+.54*(1-t*t)
        h = (.94+.14*t)*max(0,1-t*t)**.67
        return point(x,y+f*h,.86+.13*f)
    rows = [[aperture(t,f) for t in steps] for f in (-1,1)]
    mesh.patch(_metres(rows),m.FRECKLE,JOINT,
               lambda i,p:.69+.17*(i<count)+.12*steps[i%count]**2,reverse=s<0)
    if detail!=2:
        return
    if lead:
        # A soft rolled edge on the underside catches bounce from the street.
        for sign in (-1,1):
            rim = [rows[int(sign>0)]]
            for u, lift in ((.42,2.25 if sign<0 else 1.58),(1,-.34)):
                outer = []
                for t,p in zip(steps,rim[0]):
                    x = p[0]+s*t*u*2.15
                    y = p[1]+sign*u*(3.25-1.8*t*t)
                    outer.append(point(x,y,lift))
                rim.append(outer)
            mesh.patch(_metres(rim),m.SKIN,JOINT,
                       lambda i,p:(.73,1,1)[i//count],reverse=s*sign<0)
            _soft_join(mesh,rim,point,(.20,.29,.96))
    crease = [(16,-.7,.06),(18,.2,.32),(20,2.7,.43),(21,6,.08)]
    _stripe(mesh,point,[(s*x*breadth,base+y,w) for x,y,w in crease],m.SKIN,.81,.76)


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
        _nostril(mesh,point,role,detail,s)
        if detail==2:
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


def _ears(mesh, role, detail, s):
    # One continuous shell wraps from the back over the rounded helix,
    # through the antihelix and down into the concha. The lower folds
    # diminish towards the earring. The front rim is buried in the temple.
    contour = [( 0,28),( 6,27),(11,24),(14,18),(15,11),(14,4),(12,-4),
               ( 8,-12),(4,-19),(-1,-23),(-6,-23),(-10,-19),(-11,-13),
               (-10,-7),(-13,2),(-12,13),(-7,24)]
    # Radius, projection, and bounce light in each ring.
    rings = [(.15,-11,.86),(.77,-7,.83),(.97,-2,.83),(1,1,.88),(.89,4,.95),
             (.73,.7,.76),(.57,3.8,.88),(.39,1.4,.74),(.21,-1,.62),(.03,-1.7,.49)]
    if detail==1:
        contour = contour[::3]
        rings = [rings[i] for i in (0,1,3,9)]
    rows = []
    for radius,depth,shade in rings:
        row = []
        for u,v in contour:
            forward = radius*u-.12*v*radius+1.6*radius
            relief = depth if depth<0 else depth*(.31+.69*m.smooth(-17,2,v))
            relief += 2.5*exp(-((u+10)/5)**2-((v+6)/7)**2)*sin(pi*radius)
            row.append((s*(87.4+.55*forward+.835*relief),
                        -22+radius*v,-11+.835*forward-.55*relief))
        rows.append(row)
    mesh.patch(_metres(rows),m.SKIN,JOINT,
               lambda i,p:rings[i//len(contour)][2],wrap=True,reverse=s>0)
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
    def contour(p,angle,ring):
        if ring < 2:
            return p
        # A pair of tendons travel from the clavicle behind the ear.
        axis = abs(np.arctan2(sin(angle),cos(angle)))
        tendon = exp(-((axis-(.71 if ring==2 else 1.14))/.32)**2)
        return p[0]+.0031*tendon*sin(angle),p[1],p[2]-.0046*tendon*cos(angle)
    mesh.profile([(1.365,0,.001,.083,.061), (1.412,0,0,.060*neck,.053),
                  (1.459,0,-.011,.052*neck,.049), (1.517,0,-.012,.059*neck,.058)],
                 m.SKIN, lambda p: m.skin(m.CHEST,m.HEAD,m.smooth(1.405,1.503,p[1])),
                 (8,12,18)[detail], shape=contour,
                 shade=lambda i,p: 1-.39*m.smooth(1.416,1.484,p[1]))
    if detail==2:
        # A soft tangent transition where the neck enters the skull. Leave
        # the jaw line in front and the sewn chest ring at 1.412 m intact.
        for i in range(start,len(mesh.pos)):
            x,y,z = mesh.pos[i]
            if 1.45<y<1.518:
                radial = np.array([x/neck,-.012,z+.013])
                distance = np.hypot(radial[0],radial[2])
                w = 1-m.smooth(.002,.026,abs(distance-.051))
                w *= m.smooth(-.09,-.031,z)*(1-m.smooth(1.49,1.527,y))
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
        # Feather both ends. The atlas is densest at the roots, so a square
        # leading edge would print a row of dark bars against the forehead.
        half = width*(.11+.42*sin(v[i]*pi)**.65+.045*(1-v[i]))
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


def _lock(mesh, path, detail, shade=1, slot=m.HAIR, flat=.56, accent=False, smooth=False, split=False):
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
        profile = [(-1,.03,0),(-.68,.74,.19),(-.07,1,.46),(.61,.79,.78),(1,.04,1),(.09,-.70,.57)]
    n = len(profile)
    if detail==2 and guide[-1,3]<6:
        guide[-1,3] = min(guide[-1,3],.24)
    rows, normals = [], []
    directions = np.diff(guide[:,:3],axis=0)
    lengths = np.linalg.norm(directions,axis=1)
    directions /= lengths[:,None]
    progress = np.r_[0,np.cumsum(lengths)]/sum(lengths)
    phase = np.dot(guide[0,:3], [.073,.112,-.057])
    crests = []
    for i, (x,y,z,radius) in enumerate(guide):
        p = np.array([x,y,z])
        if detail==2 and guide[-1,3]<1.:
            radius *= 1-.46*m.smooth(.77,1,progress[i])
        before, after = directions[max(0,i-1)],directions[min(i,len(directions)-1)]
        axis = m.norm(before+after)
        if i==0:
            up = m.norm(p-[0,25,-8])
            if abs(np.dot(axis,up))>.995:
                up = np.array([1.,0,0]) if abs(axis[0])<.9 else np.array([0,1.,0])
        up = m.norm(up-axis*np.dot(axis,up))
        across = np.cross(axis,up)
        if detail==2:
            # Keep the crest on the lit side of a bend. A small roll and
            # varying fullness separate adjacent locks along their length.
            outside = m.norm(p-[0,21,-8])
            roll = .18*np.dot(across,outside)+.065*sin(phase+progress[i]*7)
            up = m.norm(up+across*roll)
            across = np.cross(axis,up)
            depth = flat*(1+.17*sin(phase+progress[i]*8))
            crests.append((up,across,depth))
        else:
            depth = flat
        # Tight turns compress the inside edge. Constrain it to the local
        # radius of curvature so the ribbon never folds over its own crest.
        curvature = (after-before)/max(1.,.5*(lengths[i-1]+lengths[min(i,len(lengths)-1)]))
        line, lights = [], []
        for u,v,_ in profile:
            offset = radius*(across*u+up*v*depth)
            offset /= max(1.,np.dot(offset,curvature)/.76)
            line.append(p+offset)
            lights.append(m.norm(across*u+up*v/depth))
        rows.append(line)
        normals.append(lights)
    if detail==2 and len(rows)>5:
        # A smooth centreline alone leaves corners where a broad lock
        # tightens. Fair the outer rails too, keeping the endpoints fixed.
        rows = np.asarray(rows)
        amount = .22 if smooth else .13
        rows[1:-1] += amount*(rows[2:]+rows[:-2]-2*rows[1:-1])
    def sheen(i,p):
        u = progress[i//n]
        edge = profile[i%n][1]
        return shade*(.66+.23*edge+.08*sin(pi*u)+(.12 if accent else 0)*edge)
    start = len(mesh.pos)
    mesh.patch(_metres(rows),slot,JOINT,sheen,wrap=True,reverse=True)
    if detail==2:
        span = .80 + .17*sin(phase)**2
        base = (1-span)*(.5+.48*cos(phase))
        _surface_uv(mesh, [(base+span*u,v) for v in progress for _,_,u in profile])
        # Area-weighting alone favours the broad panels next to a bend. Mix
        # in the transported normal to soften the joins and keep the flow.
        geometric = np.array(mesh.normal[start:]).reshape(-1,n,3)
        normals = .66*np.asarray(normals)+.34*geometric
        normals[1:-1] = .17*normals[:-2]+.66*normals[1:-1]+.17*normals[2:]
        normals /= np.maximum(1e-10,np.linalg.norm(normals,axis=2,keepdims=True))
        mesh.normal[start:] = normals.reshape(-1,3)
        if width < 2.6:
            return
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
            overlay.append(layer+radial*(.36+.12*guide[i,3]))
        _card(mesh,overlay,min(21,4.7+width*.69),.76*shade)
        if split:
            # A fine, separately lit lock peels off the wave and rejoins
            # farther down. Both tips start inside the opaque parent volume.
            branch = []
            side = 1. if sin(phase)>0 else -1.
            for i in np.rint(np.linspace(0,len(rows)-1,10)).astype(int):
                u = progress[i]
                normal, lateral, depth = crests[i]
                wave = sin(pi*u)
                edge = side*(.27+.54*wave+.15*sin(phase+6*u))
                pos = guide[i,:3]+guide[i,3]*(edge*lateral+normal*depth*(.41+.42*wave))
                r = .14+min(4.5, width*.19)*wave**.73
                branch.append((*pos,r))
            _lock(mesh,branch,2,shade*.97,flat=.78)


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
        peak = -2.6*exp(-((a+.07)/.20)**2) + .66*sin(12*a+.3)+.35*cos(18*a-.8)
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
    # The dense ends start UNDER the hairline. Only tapered ends meet the
    # complexion, following the sweep outwards at the temples.
    for s in (-1,1):
        for i in range(7 if short else 3):
            a = s*((.08 if short else .66)+.158*i+.025*sin(i*3+s))
            bend = s*(.12+.05*cos(2*i+s))
            _card(mesh,[root(a-bend,10,4),root(a-.62*bend,6.6,6.4),
                        root(a,2.1,3.2),root(a+.28*bend,-1.6,.15)],
                  6.8+1.7*cos(i+s),.88)


def _cap(mesh, role, detail):
    short = role in ("niko", "courier")
    bob = role == "market"
    width = 103 if bob else (93 if short else 98)
    height = {"niko": 129, "courier": 141}.get(role,145)
    back = -76 if bob else (-70 if role == "bay" else -55)
    if detail==2 and role in ("bay","market","lea"):
        back += 13
    depth = 119 if short else 127

    def scalp(a, t, extra=0):
        # Recede at the temples to leave the ears and the frame arms clear.
        front = m.smooth(-.52, .94, cos(a))
        hairline = {"courier": 69, "niko": 75, "lea": 75, "market": 61}.get(role,72)
        end = back+(hairline-back)*front
        end += (3*cos(6*a+.75)-2.4*cos(11*a+.18)+1.22*sin(19*a+.46))*(1-.79*front)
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
            mass = max(mass, (.96-.17*front)*m.smooth(.46,.79,t))
        if detail==2 and not short and role!="crew":
            # Roll under at the nape, where the thinner ends curl outwards.
            mass *= 1-.065*m.smooth(.84,1,t)*(1-front)
            y += 3.8*sin(4*a+1.6)*m.smooth(.53,1,t)*(1-front)
            # Support the swept fringe from underneath. Keep a little
            # daylight beside the free ends, never at the part itself.
            mass *= 1+.115*front*exp(-((t-.72)/.19)**2)
        if short:
            # A padded crown under the coils sits on a close taper. Leave a
            # smaller strip of exposed fade at the forehead than at the ear.
            threshold = .71 if role == "courier" else .85
            pad = 1-m.smooth(threshold,threshold+.14,t)
            mass *= 1+.08*pad+.21*(1-t)**3
            mass *= 1-.07*m.smooth(.86,1,t)*front
            if detail==2:
                # Cut close behind the ears but leave a soft shelf under
                # the curls instead of a vertical wall down the nape.
                mass *= 1-.032*m.smooth(.48,.98,t)*(1-front)
                y += 3.8*sin(4*a+1.7)*sin(pi*t)**2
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


def _knot(mesh, center, outward, across, size, phase, curl):
    """A cropped coil returning into the crown, with a tucked spiral tip."""
    first = m.norm(across-outward*np.dot(outward,across))
    du = first*cos(phase)+np.cross(outward,first)*sin(phase)
    dv = np.cross(outward,du)
    # Keep the denser rings around the fringe and temples, where the edge
    # of each curl is exposed against skin or sky.
    n = 10 if outward[2]<-.44 else 8 if abs(outward[0])>.62 else 6
    rows, lighting = [], []
    for r, lift, twist in [(.65,-.62,0),(.97,-.09,.22),(.88,.37,.50),
                           (.53,.68,.77),(.016,.69,1.07)]:
        row = []
        for j in range(n):
            angle = tau*j/n+twist
            cross = du*cos(angle)+dv*sin(angle)
            sweep = (1.10+.12*cos(phase))*du*cos(angle)+.91*dv*sin(angle)
            reach = r*(1+.037*cos(3*angle+phase)+.052*sin(angle+4*twist))
            height = lift+.073*r*sin(2*angle+phase)
            line = center+size*(reach*sweep+height*(outward+.29*du+.12*dv))
            row.append(line)
            lighting.append(m.norm(.72*r*cross+(.47+.49*lift)*outward))
        rows.append(row)
    start = len(mesh.pos)
    mesh.patch(_metres(rows),m.HAIR,JOINT,lambda i,p:
               (.50,.73,.92,.99,.87)[i//n]*(.91+.09*cos(phase)),wrap=True,reverse=True)
    for i,light in enumerate(lighting):
        f = (.66,.31,.14,.08,0)[i//n]
        mesh.normal[start+i] = m.norm(f*mesh.normal[start+i]+(1-f)*light)
    _surface_uv(mesh, [(abs(1-2*c/n),v) for v in (0,.31,.59,.79,1) for c in range(n)])
    # Lift a return loop from selected tufts. The mass carries the shading,
    # the loop breaks the silhouette, and the card feathers the free edge.
    arc = [(center+size*(du*u+dv*v+outward*h)) for u,v,h in
           [(-.54,-.18,-.21),(-.71,-.41,.40),(-.38,-.56,.71),(.17,-.50,.81),
            (.64,-.17,.78),(.69,.33,.59),(.36,.53,.44),(.12,.22,.09)]]
    if curl:
        _lock(mesh,[(*p,size*r) for p,r in zip(arc,(.12,.21,.23,.19,.16,.13,.09,.015))],
              2, .99, flat=.82)
    else:
        _card(mesh,arc,size*.76,.89)


def _coils(mesh, role, detail, scalp):
    courier = role=="courier"
    if not detail:
        _egg(mesh, (0,99,-12), (88,59,103), m.HAIR, 8, 4)
        return
    counts = (42 if courier else 46,) if detail==2 else (4,9,13)
    for k,count in enumerate(counts):
        for i in range(count):
            if detail==2:
                # A phyllotactic distribution avoids concentric rows even
                # when the head is seen in silhouette from across the street.
                a = 2.399963*i+.139*sin(i*1.35)
                t = ((i+.42)/count)**.52
            else:
                a = tau*(i+.48*k+.11*sin(i*2.4))/count
                t = (k+.74+.21*cos(i*4.8+k))/(len(counts)-.26)
            front = m.smooth(-.3,1,cos(a))
            sway = .72+(.174 if detail==2 else .22)*front
            factor = .81+.14*m.smooth(.12,.95,cos(a)) if courier else 1
            p = scalp(a,t*sway*factor)
            normal = m.norm(p-[0,14,-10])
            along = np.array([cos(a),0,sin(a)])
            size = (11.4 if courier else 14.2)*(1+.14*cos(9*a))
            size *= 1-.27*abs(sin(a))**4*t*t
            if detail==1:
                _egg(mesh,p,(size*1.35,size*1.3,size*1.35),m.HAIR,5,4)
            else:
                tuck = 1+.56*size*(1-m.smooth(33,82,p[1]))
                loop = i%4==1 if courier else i%3==0
                _knot(mesh,p-normal*tuck,normal,along,size*(1.52+.19*sin(i*2.3)),7.3*a,
                      loop and abs(normal[0])<.73)
    if detail==2:
        # Break up the ends of the fade where it meets the centre part.
        tips = ([(-.71,.82,13.4),(-.08,.88,15.2),(.32,.89,14.4),(.74,.84,14.7)]
                if courier else [(-.18,.92,14.6)])
        for a,t,r in tips:
            p = scalp(a,t)
            normal = m.norm(p-[0,14,-10])
            _knot(mesh,p-normal,normal,np.array([cos(a),0,sin(a)]),r,4*a,False)
        # A broken rim of small ringlets at the temples and over the brow.
        # Leave the courier's high taper and Niko's fuller crown distinct.
        for i in range(10 if courier else 15):
            a = i*2.399963+.31*sin(i)
            front = m.smooth(-.3,1,cos(a))
            t = (.53+.31*front if courier else .71+.16*front)-.066*cos(i*4.1)
            p = scalp(a,t)
            axis = m.norm(p-[0,14,-10])
            curl = np.array([cos(a),0,sin(a)])
            up = np.cross(curl,axis)
            radius = (10.4 if courier else 12.2)*(1+.18*sin(3*a))
            # Hook back into the crown. Below the temples an open ring
            # would project entirely outside the head in three-quarter views.
            if p[1]<56 or front<.66:
                continue
            wave = [p+radius*(axis*z+curl*x+up*y) for x,y,z in
                    [(.85,-.63,-.50),(.62,-.54,.21),(.24,-.36,.51),
                     (-.26,-.04,.64),(-.44,.27,.54),(-.38,.54,.27),(-.11,.66,-.41)]]
            if i%2 and p[1]>73:
                _lock(mesh,[(*v,r) for v,r in zip(wave,(1.6,2.3,2.5,2.2,1.75,1.3,.24))],
                      2, .94, flat=.88)
            _card(mesh,wave,7+2*sin(a),.91)


def _bun(mesh, detail):
    if detail==2:
        # The bun has a dark continuous underlayer. Every visible end of
        # the spiral folds into it before reaching the central knot.
        angles = np.linspace(-pi,pi,17)
        latitudes = np.linspace(-1.568,1.568,9)
        _scalp_strip(mesh, [[(21+75*cos(b)*sin(a),157+62*sin(b),57-73*cos(b)*cos(a))
                            for a in angles] for b in latitudes],angles,np.linspace(0,1,9))
        for i in range(6):
            path = []
            for t in np.linspace(0,1,16):
                a = tau*i/6+(2.05+.28*sin(4*i))*t+.19*sin(5*t+i)
                b = -1.05+2.50*t+.08*sin(4*t+i)
                r = (77+4*sin(3*a+.4)+2.5*sin(7*t+i))*cos(b)
                w = 3+(21+3*cos(4*i))*sin(pi*t)**.66
                path.append((20+r*sin(a),153+64*sin(b)+3.6*cos(2*a)-13*t**7,
                             57-r*cos(a),w))
            _lock(mesh,path,detail,.92+.08*sin(i*1.9),accent=i%3==0,split=i==3)
        # Loose turns sit across the tie; offset their crests to keep the
        # knot from reading as a regular radial fan in a three-quarter view.
        _lock(mesh, [(-15,136,-2,6),(-37,170,7,10),(-27,199,21,10),
                     (4,215,19,8),(33,211,4,5),(48,192,-7,4),(62,164,-1,1)],
              detail, flat=.74, smooth=True)
        _lock(mesh, [(60,132,34,2),(84,145,20,7),(98,168,26,8),(86,195,39,7),
                     (62,206,35,6),(44,191,21,3),(58,166,19,.4)],
              detail, flat=.75, smooth=True)
        _wisp(mesh,[(6,195,41),(5,213,23),(26,224,15),(60,219,12),
                    (79,202,9),(82,176,3),(72,155,0)],2.3,smooth=True)
        _wisp(mesh,[(-31,166,19),(-48,178,12),(-57,175,16),(-61,155,25),
                    (-54,143,39),(-37,136,54)],1.8,smooth=True)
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
    _stroke(mesh,[(37,126,-56),(49,132,-73),(63,124,-83),(75,110,-87),(82,94,-74)],
            [2.4,4.6,4.6,4.4,2.4],GOLD,6 if detail==2 else 3)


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
            _lock(mesh, [(s*x,y,z,r) for x,y,z,r in [(61,46,-82,4),(79,29,-78,9),
                         (89,17,-63,8),(91,4,-42,5),(87,-13,-33,1.2),(85,-21,-28,.3)]],
                  detail,smooth=True)
            _wisp(mesh,[(s*x,y,z) for x,y,z in [(22,-47,101),(49,-33,115),(58,-47,143),
                  (61,-69,155),(54,-88,154),(36,-100,134),(27,-109,118)]],1.86,smooth=True)
        for i in range(7):
            a = tau*i/7
            b = a+.49*sin(2*i)
            _lock(mesh, [(0,-36,77,18), (30*sin(a),-38,123+15*cos(a),21),
                         (49*sin(a),-58+10*cos(a),126+39*cos(a),19),
                         (53*sin(b),-85+12*cos(a),128+41*cos(b),18),
                         (45*sin(b+.3),-108+6*sin(b),126+39*cos(b+.3),14),
                         (47*sin(b+.7),-115+9*cos(a),121+39*cos(b+.7),7),
                         (39*sin(b+.82),-103+10*cos(a),115+41*cos(b+.82),.3)], detail)


def _bay_nape(mesh, detail, scalp):
    # Seen continuously by the chase camera. The lower layer curls back up
    # towards the ears. A second layer crosses it from the crown to the nape.
    n = 8 if detail==2 else 7
    for i in range(n):
        a = .89+i*(tau-1.78)/(n-1)
        path=[]
        side = 1 if a<pi else -1
        for u in np.linspace(0,1,12 if detail==2 else 10):
            wave = sin(6*u+.8*cos(a*3))
            b = a + side*(.20*wave-.15*(1-u))
            if detail==2:
                b += .13*sin(7.7*u+2.35*i)
            p = scalp(b,.23+.82*u, 1+4*wave)
            p[1] += 6*cos(2.6*i)-10*u**3+22*u**9
            p += np.array([sin(b),0,-cos(b)])*(8*sin(pi*u)+10*u**6)
            width = 2+(23+5*cos(i*2.9))*sin(pi*u)**.58
            path.append((*p,width))
        _lock(mesh,path,detail,.92+.08*cos(4*i),accent=i%3==0,split=i in (1,5))
    if detail != 2:
        return
    for side in (-1,1):
        def sweep(path,accent=False):
            _lock(mesh,[(side*x,y+4*side,z+9*sin(i*pi/(len(path)-1)),r)
                        for i,(x,y,z,r) in enumerate(path)],
                  detail,smooth=2,accent=accent)
        sweep([(-12,130,13,9), (24,132,43,23), (46,114,80,27),
               (47,85,103,23), (59,66,103,19), (83,64,78,13),
               (92,79,63,5), (86,88,49,.7)], True)
        sweep([(-8,66,99,10), (26,64,110,24), (43,41,117,25),
               (55,17,109,23), (78,14,87,18), (100,33,69,8),
               (105,43,35,.6)])
        sweep([(11,3,95,6),(40,-25,106,11),(71,-27,94,11),
               (85,-9,74,7),(103,-11,48,3),(102,-26,45,.3)])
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
    n = (7 if lea else 11) if detail == 2 else 9
    for i in range(n):
        edge = 1.17 if lea else .72
        a = edge+i*(tau-2*edge)/(n-1)
        path = []
        sign = 1 if a<pi else -1
        for u in np.linspace(0,1,(10 if lea else 11) if detail==2 else 8):
            phase = sin(a*4.7+u*7.7)
            if lea:
                # Sweep from the nape in towards the tie.
                b = a + sign*(.46*u+.11*phase-.09)
                t = 1.02 - u*.81
                p = scalp(b,t,1+4*phase+8*sin(pi*u))
                p += np.array([18,0,33])*u**3
                p[1] += 5*sin(a+3*u)+8*(1-u)**5
            else:
                # Shoulder-length waves turn towards the neck at the tips.
                b = a + sign*(-.27*(1-u)+.14*phase)
                t = .10 + u*.94
                p = scalp(b,t,4+4*phase+12*sin(pi*u)**2)
                p[1] += 6*phase-18*u**3+20*u**7
                p += np.array([sin(a),.15,-cos(a)])*(14*u**4-19*u**10)
            width = 2+(26+4*sin(2*i))*sin(pi*u)**.63
            path.append((*p,width))
        _lock(mesh,path,detail,.92+.08*cos(4*i),accent=i%4==0)


def _fringe(mesh, detail, bay, lea):
    # Independent left and right fringe, including the curl falling across
    # the forehead and the thin, escaping tendrils beside Lea's gold hoops.
    for s in (-1,1):
        rise = 1 if s==1 else -6
        def fore(curve, slot=m.HAIR, accent=False, smooth=False, split=False):
            # Start both halves of a part at the same off-centre root;
            # stagger the crests and vary the fall at the temples.
            path = []
            for x,y,z,r in curve:
                root = (1-m.smooth(0,68,abs(x))) * m.smooth(43,83,y)
                dx = root*(-9 if lea else 11 if bay else -15)
                dy = s*3.2*sin(x*.047 + y*.012)*m.smooth(0,57,y)
                path.append((s*x+dx, y+rise+dy, z-2.8*s*sin(.056*x), r*(1+.07*s)))
            _lock(mesh, path, detail, slot=slot, accent=accent, smooth=smooth, split=split)
        extra = 8 if lea else 5 if bay else 3
        if bay:
            fore([(-6,104,-37,10),(22,132,-64,21),(58,123,-80,22),
                  (75,99,-88,23),(82,83,-87,19),(99,80,-71,13),
                  (106,91,-52,8),(100,104,-46,5),(86,103,-46,.2)],
                 accent=True,smooth=extra,split=s>0)
            fore([(-6,86,-78,2),(11,103,-98,13),(41,107,-112,19),
                  (59,84,-111,22),(60,62,-104,17),(78,45,-96,15),
                  (94,44,-75,16),(101,58,-58,15),(96,73,-47,8),
                  (88,76,-55,1)],accent=True,smooth=extra,split=True)
        else:
            fore([(-5,92,-55,5),(17,119,-79,19),(45,118,-99,24),
                  (62,90,-105,22),(76,69,-101,16),(94,66,-84,14),
                  (101,80,-66,11),(95,94,-46,6),(78,99,-47,.2)],
                 accent=True,smooth=extra)
            fore([(-4,76,-92,2),(4,94,-105,12),(21,102,-116,16),
                  (39,89,-118,18),(48,65,-114,15),(61,48,-105,16),
                  (80,35,-88,17),(89,31,-68,15),(89,36,-50,10),
                  (72,29,-26,.24)],accent=True,smooth=extra,split=True)
        if detail==2:
            def stray(points, width, smooth=False):
                _wisp(mesh,[(s*x,y+rise,z) for x,y,z in points],width,smooth=smooth)
            # A split at the part, then individual strands slip past the
            # main wave and sweep back behind the tops of the ears.
            if not bay:
                stray([(-1,81,-84),(4,90,-114),(17,104,-127),(35,101,-128),
                       (48,76,-121),(51,63,-115),(64,44,-105)],2.3,True)
                stray([(50,79,-116),(60,58,-116),(73,46,-113),(86,38,-96),
                       (88,23,-81),(83,8,-66),(84,-1,-43)],1.9,True)
            stray([(80,51,-81),(99,54,-75),(109,66,-61),(107,87,-46),
                   (92,99,-38),(77,86,-32)],1.52,True)
            if bay or lea:
                # Finer sideburns taper into the skin immediately in front
                # of the helix, below the wider locks swept over the ear.
                fore([(75,54,-69,5),(84,36,-74,9),(92,21,-64,9),
                      (92,9,-45,6),(85,0,-38,3),(83,-12,-32,.15)],smooth=True)
                stray([(16,94,-74),(17,123,-90),(35,136,-99),
                       (66,123,-95),(76,100,-108),(95,75,-90)],.76,True)
                if lea:
                    stray([(31,80,-126),(47,64,-133),(61,48,-124),
                           (87,43,-103),(97,53,-76),(96,69,-59),(76,78,-50)],1.13,True)
                stray([(90,83,-37),(102,65,-40),(107,34,-39),(102,19,-61),
                       (92,17,-83),(87,26,-92),(79,34,-92)],.90,True)
        if lea:
            fore([(44,69,-109,8),(57,41,-112,11),(78,30,-101,10),
                  (84,6,-86,8),(74,-16,-79,7),(71,-33,-84,5.8),
                  (84,-51,-94,4.8),(87,-70,-96,3.9),(77,-86,-90,2.5),
                  (72,-102,-82,1.1),(83,-115+s*8,-78,.12)],smooth=8)
            if detail==2:
                stray([(72,29,-100),(86,12,-92),(83,-6,-89),(74,-27,-81),
                       (80,-44,-91),(89,-67,-91),(86,-84,-87),(71,-99,-82)],1.19,True)
                stray([(78,27,-88),(78,4,-86),(67,-14,-83),(72,-34,-83),
                       (84,-60,-96),(79,-81,-96),(71,-87,-91)],.85,True)
                stray([(68,47,63),(92,20,61),(100,-11,52),(91,-37,47),
                       (77,-54,51),(81,-66,66)],1.6,True)
        elif not bay:
            fore([(44,62,-104,12),(69,49,-106,20),(90,33,-99,19),
                  (101,9,-80,15),(87,-13,-69,11),(95,-38,-61,7),
                  (113,-46,-46,3),(124,-29,-29,.32)],smooth=4)
            if detail==2:
                fore([(63,91,-67,6),(86,59,-91,12),(99,32,-83,9),
                      (112,17,-64,7),(122,-8,-49,5),(117,-22,-48,2),(106,-27,-51,.2)],
                     smooth=True)
        if detail == 2 and not lea:
            fore([(37,124,-40,6), (68,112,-65,16), (83,90,-69,17),
                  (96,83,-57,16), (111,91,-44,7), (105,108,-32,.5)])
    if detail==2 and lea:
        _lock(mesh,[(-7,76,-87,2),(-2,91,-114,7),(8,109,-123,6),
                    (28,116,-117,5),(47,107,-110,3.8),(51,95,-101,.2)],2,smooth=True)
    if bay:
        _lock(mesh, [(-42,104,-53,7),(-31,133,-82,18),(-4,132,-108,24),
                     (17,106,-127,22),(12,73,-136,17),(-2,51,-132,12),
                     (5,34,-128,7),(19,34,-125,3),(30,45,-118,.20)],
              detail,accent=True,smooth=8,split=True)
        if detail==2:
            _lock(mesh, [(32,106,-82,8),(48,131,-86,11),(39,143,-94,9),
                         (20,142,-108,8),(13,134,-120,5),(22,121,-121,.4)],2,smooth=3)
            _wisp(mesh,[(-39,124,-65),(-20,146,-81),(12,139,-114),(35,111,-133),
                        (31,78,-143),(14,58,-149),(1,41,-143),(16,28,-132)],2.1,smooth=True)
            _wisp(mesh,[(15,111,-124),(13,85,-152),(-5,63,-152),(-7,45,-147),
                        (6,36,-140),(17,38,-130)],1.61,smooth=True)
            for s in (-1,1):
                _wisp(mesh,[(s*x,y,z) for x,y,z in [(61,74,99),(93,61,97),
                      (102,57,79),(105,72,61),(95,89,59),(81,86,61)]],2.08,smooth=True)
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
