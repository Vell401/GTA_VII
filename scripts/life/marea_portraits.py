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
ROOT, SUN, SHADOW, ROSE = 26, 27, 28, 29
ROLES = ("bay", "lea", "niko", "crew", "courier", "market")


def _metres(points):
    return (np.asarray(points) + [0, EYES_MM, 0]) * .001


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
    (-121, 10, 87, -54), (-118, 26, 100, -16), (-110, 42, 110, 14),
    (-98, 56, 111, 32), (-86, 65, 110, 45), (-77, 70, 114, 55),
    (-68, 73, 116, 63), (-59, 76, 115, 70), (-48, 80, 114, 79),
    (-40, 82, 114, 83), (-35, 83, 115, 86), (-29, 85, 115, 89),
    (-23, 86, 115, 92), (-15, 87, 115, 94), (-7, 87, 114, 96),
    (1, 86, 113, 97), (10, 86, 114, 98), (19, 86, 116, 99),
    (28, 87, 117, 99), (43, 88, 116, 97), (64, 87, 112, 93),
    (86, 80, 101, 82), (106, 66, 83, 67), (122, 44, 56, 44), (130, 9, 17, 7)]

# Width, chin, nasal bridge, tip projection, nose breadth, cheek volume.
_SCULPT = {
    "bay":     (1.02,  6, 14, 14, 1.00, 5),
    "lea":     ( .97, -4, 11, 17,  .96, 7),
    "niko":    ( .97,  8, 16, 15, 1.17, 5),
    "crew":    (1.04,  2, 12, 16, 1.07, 8),
    "courier": ( .96,  4, 10, 16, 1.24, 6),
    "market":  (1.00,  0, 14, 17,  .94, 7)}


def _skull(mesh, role, detail):
    scale, jaw, bridge, tip, breadth, cheek = _SCULPT[role]
    stations = ([0, 3, 7, 11, 15, 19, 22, 24],
                [0, 2, 4, 6, 8, 10, 11, 13, 15, 17, 19, 21, 23, 24],
                range(len(_STATIONS)))[detail]
    # Concentrate the angular samples around the nose and lips.
    angles = ([0, 32, 63, 90], [0, 9, 19, 33, 48, 66, 90],
              [0, 4, 8, 12, 17, 22, 28, 34, 41, 49, 58, 68, 79, 90])[detail]
    angles = np.radians([-a for a in angles[:0:-1]] + angles)
    rear = np.linspace(pi/2, 1.5*pi, (5, 9, 13)[detail])[1:-1]
    rings = []
    for i in stations:
        y, width, front, back = _STATIONS[i]
        width = scale*width + jaw*exp(-((y+91)/29)**2)
        # Tuck the hidden upper skull inside the close-cropped fades and the
        # inner liner of the hard hat, even on the sparse street profile.
        upper = m.smooth(37,99,y)
        width *= 1-.22*upper
        front *= 1-.11*upper
        back *= 1-.24*upper
        side = -12 - 59*m.smooth(94, 123, -y)
        row = []
        for a in angles:
            x = width*sin(a)

            def hill(cx, cy, rx, ry):
                return exp(-((abs(x)-cx)/rx)**2-((y-cy)/ry)**2)

            relief = (bridge*hill(0, -7, 12*breadth, 32) + tip*hill(0, -30, 14*breadth, 13)
                      + 10*hill(13*breadth, -34, 7*breadth, 7)
                      - 5.2*hill(37, 3, 24, 13) + 4*hill(35, 22, 31, 10)
                      + cheek*hill(52, -23, 24, 19) + 4*hill(0, -65, 34, 19)
                      + 5*hill(0, -104, 32, 13) - 2*hill(32, -58, 8, 9)
                      + 3*hill(25, -68, 23, 26))
            z = side - (front + side + relief)*max(0, 1-abs(sin(a))**2.25)**.45
            row.append((x, y, z))
        row.extend((width*sin(a), y, side-(back-side)*cos(a)) for a in rear)
        rings.append(row)
    # Turn the underside of the chin in towards the neck. The last ring is
    # inside the neck even when the head turns.
    rings.insert(0, [(x*.55,-116,-36+.2*(z+74)) for x,_,z in rings[0]])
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


def _eye(mesh, role, detail, point, s):
    female = role in ("lea", "crew", "market")
    w, h = (19.1, 7.3) if role == "lea" else (18.3, 6.6)
    if role in ("crew", "courier"):
        h = 5.3
    if not detail:
        _stripe(mesh, point, [(s*18, -1, .6), (s*38, 1, 4), (s*56, 2, .5)], m.BROW, 4)
        return
    count = 13 if detail == 2 else 7
    steps = np.linspace(-.995, .995, count)

    def curve(t, up):
        rise = 1.92 if female else 1.1
        return t*rise + (h if up else -.62*h)*max(0, 1-t*t)**.82*(1+.10*t)

    def eye(x, y, lift):
        t = (s*x-37)/w
        return point(x, y, lift + 1.35 + 2.15*(1-t*t)-.011*y*y)

    def lid(t, up, offset, lift):
        return eye(s*(37+w*t), curve(t, up)+offset, lift)

    mesh.patch(_metres([[eye(s*(37+w*t), curve(t, False)*(1-u)+curve(t, True)*u, 0)
                         for t in steps] for u in (0, .5, 1)]),
               m.IVORY, JOINT, lambda i, p: (.94, .94, .53)[i//count], reverse=s < 0)
    # Irises have a dark limbal ring, amber lower half and two points of sky.
    x, y = 36*s, 1.7
    iris = 7.8 if role == "lea" else 7.1
    _disc(mesh, eye, x, y, iris, .84*h, m.IRIS, .6, count, .18)
    if detail == 2:
        _disc(mesh, eye, x, y, iris-1.1, .73*h, m.IRIS, 1.15, count,
              lambda i, p: 1 if i < count else .25)
        _disc(mesh, eye, x, y+.1, 4.7, .60*h, m.IRIS, 1.65, 9, .044)
        _disc(mesh, eye, x-3, y-3.2, .86, .7, m.GLINT, 2.1, 4, .72)
    _disc(mesh, eye, x+2.7, y+2.2, 1.75, 1.68, m.GLINT, 2.36, 6 if detail==2 else 4)
    wing = 5 if female else 2.6
    lash = 2.85 if female else 1.94
    for upper in (False, True):
        lines = []
        for f in (-.26, .74):
            line = []
            for t in steps:
                width = (lash if upper else 1.18)*(.13+.84*(1-t*t)+.64*max(0, t))
                line.append(lid(t, upper, width*f, 2.06 if upper else 1.45))
            if upper:
                line.append(point(s*(37+w+wing), 4+wing*.38+f*.23, 2))
            lines.append(line)
        mesh.patch(_metres(lines), m.LASH, JOINT, reverse=s < 0)
    if detail == 2:
        _stripe(mesh, point, [(s*(37+w*t), curve(t, True)+5, .17+.62*(1-t*t))
                              for t in steps[1:-1]], SHADOW, 1.1, .72)
        _stripe(mesh, point, [(s*(37+w*t), curve(t, False)-3, .15+.73*(1-t*t))
                              for t in steps[2:-1]], SHADOW, 1.1)
        if female:
            for t in (.65, .83):
                mesh.patch(_metres([[lid(t, True, 1, 2.6), lid(t+.14, True, .65, 2.5)],
                                    [lid(t+.25, True, 7.1, 2), lid(t+.26, True, 7, 2)]]),
                           m.LASH, JOINT, reverse=s < 0)
    # A slightly raised outer arch on one side breaks mirror symmetry.
    offset = (3.5 if s < 0 else -.8) + (0 if female else -2)
    if role == "niko":
        offset += 7
    thick = 1.08 if not female else .92
    arch = [(13, 19, 1), (18, 19, 4.7), (29, 21, 5.1), (42, 24, 4.8),
            (50, 25, 4.3), (57, 24, 2.9), (66, 17, .4)]
    _stripe(mesh, point, [(s*x, y+offset, w*thick) for x, y, w in arch], m.BROW, 2)


def _smile(mesh, role, detail, point):
    width = dict(bay=30, lea=29, niko=34, crew=30, courier=29, market=30)[role]
    fullness = 1 if role in ("lea", "courier") else .73
    steps = np.linspace(-.994, .994, 17 if detail == 2 else 9)

    def corner(t):
        rise = 7.5 if role in ("niko", "lea", "crew") else 5
        return -64 + rise*t*t - 2.3*t + .57*exp(-((abs(t)-.29)/.22)**2)

    for sign in (-1, 1):
        rows = []
        for f in (0, .54, 1):
            row = []
            for t in steps:
                w = 1-t*t
                h = 8 if sign < 0 else 4.6 + 1.5*exp(-((abs(t)-.3)/.23)**2)
                y = corner(t) + sign*h*w*f*fullness
                row.append(point(t*width, y, 1+w*(2+1.5*sin(f*pi)-1.9*f)))
            rows.append(row)
        mesh.patch(_metres(rows), m.LIP, JOINT, .64 if sign > 0 else 1, reverse=sign < 0)
    _stripe(mesh, point, [(t*width, corner(t), .31+.68*(1-t*t)) for t in steps],
            m.FRECKLE, 4.38, .50)
    for s in (-1, 1):
        x = width*s
        _stripe(mesh, point, [(x-1*s, corner(s)-.6, .35), (x, corner(s), 1.3),
                              (x+2*s, corner(s)+2, .23)], m.FRECKLE, 2.2, .57)
        nose = _SCULPT[role][4]
        _stripe(mesh, point, [(s*x*nose, y, w) for x, y, w in
                              [(6,-40,.24), (9,-39.2,1.13), (13,-38.5,1.22), (16,-39,.27)]],
                m.FRECKLE, 1.8, .69)
        if detail == 2 and role in ("crew", "market", "niko"):
            _stripe(mesh, point, [(s*x, y, w) for x, y, w in
                                  [(23,-41,.25),(30,-48,1.1),(35,-58,1.3),(38,-68,.12)]],
                    SHADOW, 1.1)
        if detail == 2 and role in ("lea", "bay", "crew"):
            for j in range(19 if role == "lea" else 9):
                x = 14 + (j*17+3*s)%48
                y = -21 + 10*cos(3.55*j+s)-.125*x
                r = .46 + .65*sin(j*4.82-.21*s)**2
                _disc(mesh, point, s*x, y, r, .84*r, m.FRECKLE, .86, 4)
        if role in ("niko", "courier"):
            shape = [(1,-52,2), (6,-51,4.7), (14,-51,4.5), (24,-53,3.8),
                     (32,-53,3), (36,-49,.35)]
            if role == "courier":
                shape = [(x*.85, y-1, r*.52) for x, y, r in shape]
            _stripe(mesh, point, [(s*x,y,r) for x,y,r in shape], m.BROW, 3)
    if role in ("niko", "courier"):
        # Form a short goatee along the chin instead of a separate tuft.
        cols = np.linspace(-1,1,13 if detail==2 else 7)
        length = 6 if role == "courier" else 3
        rows = [[(x*20,-116,-64+7*x*x) for x in cols],
                [(x*23,-121-length+5*x*x,-89+14*x*x) for x in cols]]
        for y,r,h in [(-116,25,5),(-110,28,6),(-100,29,5),(-95,27,3),(-91,23,2)]:
            rows.append([point(x*r,y+(1.6*cos(9*x)-4*abs(x))*(y+116)/25, h) for x in cols])
        mesh.patch(_metres(rows), ROOT, JOINT,
                   lambda i,p: .73+.27*cos(122*p[0]+53*p[1])**2)


def _ears(mesh, role, detail, s):
    n = 10 if detail == 2 else 6
    _egg(mesh, (s*87,-22,-9), (15,28,17), m.SKIN, n, 6 if detail==2 else 4, .86)
    if detail == 2:
        _egg(mesh, (s*94,-20,-18), (6,17,7), ROSE, 7, 5, .73)
        _stroke(mesh, [(s*x,y,z) for x,y,z in [(93,-32,-22), (98,-20,-22),
                (97,-5,-19), (93,1,-11), (98,-6,-2), (101,-21,-7), (98,-27,-12)]],
                [1,3,3.4,3.5,3.2,2.4,.4], m.SKIN, 5)
    if role in ("lea", "crew", "market", "courier", "bay"):
        if role == "bay" and s < 0:
            return
        r = 9 if role in ("lea", "crew", "market") else 6
        path = [(s*(94+4*cos(a)), -40-r+r*sin(a), -17+r*cos(a))
                for a in np.linspace(0, tau, 13 if detail==2 else 7)]
        _stroke(mesh, path, [2.4]*len(path), GOLD, 5 if detail==2 else 3)
    else:
        _egg(mesh, (s*93,-40,-20), (3.5,3.5,3.5), GOLD, 6, 4)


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
            continue
        path = [lens(x,y) for x,y in outline+outline[:1]]
        r = 4.7 if sun else 3.4
        _stroke(mesh, path, [r if y>4 else r*.67 for _,y,_ in path], color,
                6 if detail==2 else 3, .77)
        _stroke(mesh, [lens(75,14), (s*87,12,-92), (s*91,4,-21), (s*92,-8,2)],
                [4,4,3,2], color, 5)
        if detail == 2:
            _egg(mesh, lens(72,16), (4,2.3,4), GOLD, 6, 4)
            _stroke(mesh, [lens(21,22), lens(32,23), lens(44,23)], [.1,.9,.13], WHITE, 4)
    _stroke(mesh, [(-12,10,-137), (0,14,-140), (12,10,-137)], [3.4,3.7,3.4], color, 5)


def head(mesh, role, detail):
    point = _skull(mesh, role, detail)
    neck = .93 if role in ("lea", "market") else 1.04
    mesh.profile([(1.365,0,.001,.083,.061), (1.412,0,0,.060*neck,.053),
                  (1.459,0,-.013,.048*neck,.046), (1.517,0,-.013,.054*neck,.056)],
                 m.SKIN, lambda p: m.skin(m.CHEST,m.HEAD,m.smooth(1.405,1.503,p[1])),
                 (8,12,18)[detail], shade=lambda i,p: 1-.27*m.smooth(1.423,1.478,p[1]))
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


def _lock(mesh, path, detail, shade=1, slot=m.HAIR, flat=.74, accent=False, smooth=False):
    """Oval, tapered cross sections with a narrow ridge catching the sun."""
    guide = np.array(path, dtype=float)
    if detail < 2:
        guide = guide[np.round(np.linspace(0,len(path)-1, len(path)//2+2)).astype(int)]
    elif smooth:
        # Split long waves at cubic midpoints. Tangents agree at every join.
        extended = np.vstack([guide[0],guide,guide[-1]])
        midpoints = (9*(guide[:-1]+guide[1:])-extended[:-3]-extended[3:])/16
        guide = np.vstack([np.stack([guide[:-1],midpoints], axis=1).reshape(-1,4),guide[-1]])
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
    mesh.patch(_metres(rows), slot, JOINT,
               lambda i,p: shade*(.77+.22*cos(tau*(i%n)/n)), wrap=True, reverse=True)
    if detail == 2 and accent:
        # A tapered stroke runs down the convex side of the lock.
        mesh.patch(_metres([[row[0]+(row[1]-row[0])*f*sin(pi*(i+.1)/(len(rows)-.8))
                             +.045*(row[0]-guide[i,:3]) for f in (.1,.35)]
                            for i,row in enumerate(rows)]), SUN, JOINT, .67, reverse=True)


def _cap(mesh, role, detail):
    short = role in ("niko", "courier")
    bob = role == "market"
    width = 105 if bob else (100 if short else 102)
    height = 146 if short else 150
    back = -76 if bob else (-70 if role == "bay" else -55)
    depth = 128 if short else 131

    def scalp(a, t, extra=0):
        # Recede at the temples to leave the ears and the frame arms clear.
        front = m.smooth(-.52, .94, cos(a))
        hairline = {"courier": 77, "niko": 63, "lea": 62, "market": 55}.get(role,66)
        end = back+(hairline-back)*front + 4*cos(5*a+.75)
        if role == "courier":
            end += 22*abs(sin(a))**4
        if bob:
            end -= 24*abs(sin(a))**4
        end += 11*abs(sin(a))**12
        angle = .001+t*(np.arccos((end-12)/(height-12))-.001)
        y = 12+(height-12)*cos(angle)
        mass = sin(angle)
        if bob:
            mass = max(mass, .96*m.smooth(.46,.79,t))
        if short:
            # A padded crown under the coils sits on a close taper. Leave a
            # smaller strip of exposed fade at the forehead than at the ear.
            threshold = .71 if role == "courier" else .85
            pad = 1-m.smooth(threshold,threshold+.14,t)
            mass *= 1+.08*pad
            y += 6*pad
        mass *= 1+.013*cos(a*(11 if short else 8)+3*t)
        if role == "crew":
            mass *= 1-.23*m.smooth(18,73,y)
            y -= .41*max(0,y-48)
        return np.array([(width*mass+extra)*sin(a), y, -10-(depth*mass+extra)*cos(a)])

    n, rows = [(10,4),(20,6),(32,8)][detail]
    points = [[scalp(a,t) for a in np.arange(n)*tau/n] for t in np.linspace(1,0,rows)]
    points.insert(0,[p*.79+[0,3,-2] for p in points[0]])
    mesh.patch(_metres(points), ROOT if detail else m.HAIR, JOINT, wrap=True)
    return scalp


def _coils(mesh, role, detail, scalp):
    # Short fade, full at the crown. Each individual curl turns back into
    # the cap, giving an irregular hairline without transparent hair cards.
    courier = role == "courier"
    if not detail:
        _egg(mesh, (0,99,-12), (88,59,103), m.HAIR, 8, 4)
        return
    counts = (4,10,15,21) if detail==2 else (4,9,13)
    for k,count in enumerate(counts):
        for i in range(count):
            a = tau*(i+.48*k+.11*sin(i*2.4))/count
            t = (k+.74+.26*cos(i*4.8+k))/(len(counts)-.26)
            sway = .7+.24*m.smooth(-.3,1,cos(a))
            p = scalp(a, t*sway*(.86 if courier else 1))
            normal = m.norm(p-[0,14,-10])
            along = np.array([cos(a),0,sin(a)])
            up = np.cross(along,normal)
            size = (13 if courier else 14.5)*(1+.13*cos(9*a))
            size *= 1-.27*abs(sin(a))**4*t*t
            if detail == 1:
                _egg(mesh, p, (size*1.35, size*1.3, size*1.35), m.HAIR, 5, 4)
            else:
                path = []
                for j,u in enumerate(np.linspace(0,1,6)):
                    lift = (-1.12,.25,.79,.73,.32,-.86)[j]
                    q = p+size*(.79*cos(5.2*u)*along+.73*sin(5.2*u)*up+lift*normal)
                    path.append(q)
                _stroke(mesh, path, size*np.array([.74,1.01,.92,.78,.62,.34]), m.HAIR, 5,
                        .87+.12*sin(7*a))


def _bun(mesh, detail):
    _egg(mesh, (16,161,67), (82,69,75), ROOT, (8,12,14)[detail], (4,5,6)[detail])
    if not detail:
        return
    n = 8 if detail==2 else 5
    for i in range(n):
        a = i*tau/n
        path=[]
        for u in np.linspace(0,1,8):
            phi = a+2.17*u
            r = 71*sin(pi*u)**.53
            path.append((16+r*cos(phi), 102+119*u+8*sin(a), 64+r*sin(phi),
                         3+20*sin(pi*u)**.4))
        _lock(mesh, path, detail, .96 if i%2 else .81, accent=i%2==0)
    _stroke(mesh, [(47,149,-54), (61,141,-65), (83,126,-64), (95,111,-50)],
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
    n = (11 if lea else 16) if detail == 2 else 9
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
        rise = 0 if s==1 else -9
        def fore(curve, slot=m.HAIR, accent=False, smooth=False):
            _lock(mesh, [(s*x,y+rise,z,r) for x,y,z,r in curve],
                  detail,slot=slot,accent=accent,smooth=smooth)
        fore([(-5,96,-59,13), (22,118,-87,23), (49,107,-111,26),
              (60,78,-117,25), (72,58,-103,24), (96,51,-78,19),
              (107,60,-52,10), (99,78,-31,.4)], accent=True, smooth=bay)
        fore([(-5,86,-82,8), (19,96,-107,19), (39,79,-124,21),
              (48,56,-121,17), (66,43,-112,16), (87,28,-96,16),
              (92,9,-73,10), (86,-15,-37,2)], accent=True)
        if lea:
            fore([(45,63,-109,12), (61,42,-112,15), (78,27,-107,13),
                  (84,6,-89,10), (72,-20,-83,9), (70,-36,-91,7),
                  (82,-57,-105,6), (83,-73,-110,4), (73,-88,-99,3),
                  (69,-106,-90,2), (80,-124+s*8,-83,.24)],smooth=True)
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
