"""Breakwater quay rescue ring in an open, two-sided cast yoke."""

from math import cos, hypot, radians, sin, tau


TITLE = "Спасательный пост Breakwater"
CATEGORY = "Чистота и сервис"

RING_Y, RING_Z = 1.36, -.040
MAST_Z = .069

COLLIDERS = [
    ((0, .010, MAST_Z), (.196, .020, .174), 0),
    ((0, .411, MAST_Z), (.082, .782, .075), 0),
    ((0, .847, MAST_Z), (.372, .136, .043), 0),
    ((0, .959, MAST_Z), (.118, .092, .039), 0),
    ((.106, .704, .053), (.162, .033, .045), 0),
]
for side in (-1, 1):
    COLLIDERS.extend([
        ((side*.102, 1.008, MAST_Z), (.116, .100, .039), 0),
        ((side*.184, 1.078, .041), (.091, .105, .094), 0),
        ((side*.287, RING_Y, RING_Z), (.150, .237, .112), 0),
        ((0, RING_Y+side*.256, RING_Z), (.473, .090, .121), 0),
        ((0, RING_Y+side*.319, RING_Z), (.331, .059, .113), 0),
        ((0, RING_Y+side*.354, RING_Z), (.178, .028, .078), 0),
    ])
    for level in (-1, 1):
        COLLIDERS.append(((side*.245, RING_Y+level*.181, RING_Z), (.170, .134, .117), 0))


def _unit(vector):
    length = hypot(*vector)
    return tuple(value / length for value in vector)


def _cross(a, b):
    x, y, z = a
    u, v, w = b
    return (y*w - z*v, z*u - x*w, x*v - y*u)


def _tube(m, material, path, radius, sides=5, closed=False):
    """Follow the cord, carrying its cross-section through bends and over the peg."""
    across = (0, 0, 1)
    rows = []
    ends = path[1:] + [path[0]] if closed else path[1:]
    segments = [_unit(tuple(q-p for p, q in zip(a, b))) for a, b in zip(path, ends)]
    for i, point in enumerate(path):
        old = segments[i-1] if i or closed else segments[0]
        new = segments[min(i, len(segments)-1)]
        tangent = _unit(tuple(a+b for a, b in zip(old, new)))
        if abs(sum(x*y for x, y in zip(across, tangent))) > .96:
            across = (1, 0, 0) if abs(tangent[0]) < .8 else (0, 1, 0)
        side = _unit(_cross(tangent, across))
        across = _cross(side, tangent)
        normals = [tuple(a*cos(tau*j/sides) + b*sin(tau*j/sides) for a, b in zip(across, side))
                   for j in range(sides)]
        ring = [tuple(p + radius*n for p, n in zip(point, normal)) for normal in normals]
        rows.append((ring, normals))
    if closed:
        rows.append(rows[0])
    else:
        m._face(material, rows[0][0][::-1])
        m._face(material, rows[-1][0])
    for (a, na), (b, nb) in zip(rows, rows[1:]):
        for j in range(sides):
            k = (j+1) % sides
            m._face(material, (a[j], a[k], b[k], b[j]), normals=(na[j], na[k], nb[k], nb[j]))


def _ring(m, orange, tape, welt):
    # Spun through the hole. The two shell halves meet at a fine proud weld.
    section = [(.373, -.0017), (.373, .0017), (.364, .031),
               (.350, .051), (.322, .063), (.262, .063), (.231, .053),
               (.213, .030), (.208, 0), (.213, -.030), (.231, -.053),
               (.262, -.063), (.322, -.063), (.350, -.051), (.364, -.031)]
    profile_normals = []
    for i, (radius, z) in enumerate(section):
        r0, z0 = section[i-1]
        r1, z1 = section[(i+1) % len(section)]
        n0 = _unit((z-z0, r0-radius))
        n1 = _unit((z1-z, radius-r1))
        profile_normals.append(_unit((n0[0]+n1[0], n0[1]+n1[1])))

    # Each white sleeve stands slightly proud of the skin and wraps all the way around it.
    stations = (0, 12, 24, 36, 38, 45, 52, 54, 66, 78)
    rows = []
    for quarter in range(4):
        for angle in stations:
            a = radians(quarter*90 + angle)
            c, s = cos(a), sin(a)
            lift = .0019 if 38 <= angle <= 52 else 0
            points, normals = [], []
            for (r, z), (nr, nz) in zip(section, profile_normals):
                points.append(((r+lift*nr)*c, RING_Y+(r+lift*nr)*s, RING_Z+z+lift*nz))
                normals.append((nr*c, nr*s, nz))
            rows.append((points, normals, 36 <= angle < 54))
    for i, (a, na, reflective) in enumerate(rows):
        b, nb, _ = rows[(i+1) % len(rows)]
        for j in range(len(section)):
            k = (j+1) % len(section)
            material = tape if reflective else (welt if j == 0 else orange)
            m._face(material, (a[j], b[j], b[k], a[k]), normals=(na[j], nb[j], nb[k], na[k]))


def _strap(m, material, angle, section, width, offset, thickness):
    """Bend a flat strip in radial section, keeping its ends open around the cord or shell."""
    c, s = cos(angle), sin(angle)
    rows = []
    for i, (r, z) in enumerate(section):
        before, after = section[max(0, i-1)], section[min(i+1, len(section)-1)]
        nr, nz = _unit((before[1]-after[1], after[0]-before[0]))
        row = []
        for side, face in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            radius = r + (offset+face*thickness/2)*nr
            w = side*width/2
            row.append((radius*c-w*s, RING_Y+radius*s+w*c, RING_Z+z+(offset+face*thickness/2)*nz))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for j in range(4):
            k = (j+1) % 4
            m.quad(material, a[j], a[k], b[k], b[j])
    m.quad(material, *rows[0][::-1])
    m.quad(material, *rows[-1])


def _grab_line(m, line, welt):
    # The upper bight hangs across the face. The other three fall around the outer rim.
    keeper = [(.359, .024), (.384, .017), (.394, 0), (.384, -.017), (.359, -.024)]
    for degree in (45, 135, 225, 315):
        _strap(m, welt, radians(degree), keeper, .022, 0, .005)

    anchor = .382 * cos(radians(45))
    top = [(anchor, anchor, 0), (.260, .277, -.012), (.246, .278, -.041),
           (.221, .266, -.064), (.163, .251, -.070), (.080, .244, -.069), (0, .243, -.068)]
    top.extend([(-x, y, z) for x, y, z in reversed(top[:-1])])
    path = [(x, RING_Y+y, RING_Z+z) for x, y, z in top]
    for start in (135, 225, 315):
        for i in range(1, 11):
            t = i/10
            angle = radians(start+90*t)
            slack = sin(t*tau/2)
            radius = .382 + (.032 if start == 225 else .043)*slack
            path.append((radius*cos(angle), RING_Y+radius*sin(angle)-.015*slack,
                         RING_Z-.009*slack))
    _tube(m, line, path[:-1], .0058, 4, closed=True)


def _footprint(width, depth, cut):
    x, z = width/2, depth/2
    return [(u, MAST_Z+v) for u, v in ((x-cut, z), (-x+cut, z), (-x, z-cut),
            (-x, -z+cut), (-x+cut, -z), (x-cut, -z), (x, -z+cut), (x, z-cut))]


def _anchor(m, x, z, steel, dark):
    for sides, radius, low, high, material in ((8, .014, .018, .022, dark), (6, .0105, .022, .033, steel)):
        rim = [(x+radius*cos(tau*i/sides), z+radius*sin(tau*i/sides)) for i in range(sides)]
        top = [(u, high, v) for u, v in rim]
        for i, (u, v) in enumerate(rim):
            p, q = rim[i-1]
            m.quad(material, (p, low, q), top[i-1], top[i], (u, low, v))
        m._face(material, top[::-1])


def _stand(m, frame, dark, steel, rubber):
    m.prism(steel, _footprint(.204, .181, .020), 0, .018)
    m.prism(frame, _footprint(.082, .075, .007), .018, .791)
    for side in (-1, 1):
        m.profile(frame, [(side*.033, .018), (side*.073, .018), (side*.070, .029),
                          (side*.046, .110), (side*.033, .117)], MAST_Z-.008, MAST_Z+.008)
        for z in (-.059, .059):
            _anchor(m, side*.074, MAST_Z+z, steel, dark)

    # A single casting carries both rubber-lined shoes. The station number can be read from the water.
    half = [(.040, .769), (.139, .779), (.174, .785), (.188, .801), (.188, .881),
            (.173, .899), (.095, .911), (.067, .922), (.070, .952), (.106, .985),
            (.217, 1.074), (.228, 1.090), (.226, 1.108), (.207, 1.127),
            (.188, 1.130), (.171, 1.118), (.079, 1.041), (.042, 1.018), (0, 1.007)]
    outline = half + [(-x, y) for x, y in reversed(half[:-1])]
    m.profile(frame, outline, .050, .088)
    plaque = [(-.157, .791), (.157, .791), (.175, .807), (.175, .871),
              (.157, .888), (-.157, .888), (-.175, .871), (-.175, .807)]
    for side, yaw in ((-1, 0), (1, 180)):
        near, far = (.0465, .051) if side < 0 else (.087, .0915)
        m.profile(dark, plaque, near, far)
        z = (near if side < 0 else far) + side*.0008
        m.sign("LIFE RING", (0, .856, z), .231, .043, yaw, "#f1efd9")
        m.sign("BREAKWATER   07", (0, .814, z), .199, .018, yaw, "#f1efd9")
        for x in (-.157, .157):
            head = [(x+.005*cos(tau*i/5), .839+.005*sin(tau*i/5), z) for i in range(5)]
            if side < 0:
                head.reverse()
            for i in range(5):
                m.tri(steel, head[i-1], head[i], (x, .839, z+side*.0025))

    shoe = [(.293, .064), (.325, .063), (.350, .052), (.365, .031),
            (.3735, 0), (.365, -.031), (.350, -.052), (.334, -.059)]
    for degree in (-54, -126):
        angle = radians(degree)
        x, y = .317*cos(angle), RING_Y+.317*sin(angle)
        m.box(frame, (x, y, .045), (.054, .041, .033))
        _strap(m, steel, angle, shoe, .055, .0075, .0065)
        _strap(m, rubber, angle, shoe, .059, .0025, .005)
        _tube(m, steel, [(x, y, .087), (x, y, .093)], .012, 6)


def _throw_line(m, frame, steel, line, whipping):
    # An open saddle lets the whole hank lift off the post in one movement.
    arm = [(.028, .654), (.048, .652), (.142, .686), (.171, .686), (.181, .696),
           (.181, .720), (.171, .731), (.142, .723), (.044, .702), (.028, .702)]
    m.profile(frame, arm, .042, .076)
    peg = [(.168, .708, .063), (.168, .714, .047), (.168, .714, -.047),
           (.168, .716, -.064), (.168, .722, -.075), (.168, .733, -.081), (.168, .744, -.081)]
    _tube(m, steel, peg, .0095, 8)

    # The standing part turns through the lower grab eye. Successive turns fan out below the saddle.
    path = [(.267, 1.064, -.048), (.275, 1.083, -.055), (.277, 1.094, -.048),
            (.274, 1.096, -.036), (.267, 1.088, -.032), (.266, 1.071, -.039),
            (.279, 1.017, -.046), (.291, .924, -.040), (.292, .837, -.028),
            (.284, .769, -.012), (.269, .730, -.001), (.247, .711, .008),
            (.220, .710, .020), (.195, .722, .034)]
    turns, samples = 7, 12
    for i in range(turns*samples+1):
        u = i/(turns*samples)
        a = tau*i/samples
        drop = .389 - .098*u + .004*sin(tau*u)
        width = .081 - .023*u
        path.append((.168-width*sin(a), .728-drop*(1-cos(a))/2,
                     .039-.080*u+.004*(1-cos(a))/2))
    path.extend([(.141, .722, -.047), (.120, .704, -.053), (.110, .676, -.059),
                 (.112, .640, -.066), (.129, .590, -.069), (.136, .549, -.071),
                 (.136, .529, -.074), (.131, .515, -.077)])
    _tube(m, line, path[:-2], .0046, 4)
    _tube(m, whipping, path[-3:], .0057, 5)


def build(m):
    frame = m.mat("Breakwater marine enamel", "#38666a", .46, .30)
    dark = m.mat("Breakwater deep teal enamel", "#22454b", .46, .19)
    steel = m.mat("Breakwater satin stainless steel", "#a6b0a7", .41, .73)
    rubber = m.mat("Breakwater rubber cradle liners", "#38433f", .81)
    orange = m.mat("Breakwater safety orange shell", "#ed602e", .43)
    tape = m.mat("Breakwater silver white reflector web", "#f1f0dd", .31, .12)
    welt = m.mat("Breakwater moulded cord eyes and shell weld", "#c44424", .52)
    grab = m.mat("Breakwater braided grab line", "#dbd2b7", .85)
    throw = m.mat("Breakwater golden throwing line", "#e6b951", .78)
    _stand(m, frame, dark, steel, rubber)
    _ring(m, orange, tape, welt)
    _grab_line(m, grab, welt)
    _throw_line(m, frame, steel, throw, grab)
